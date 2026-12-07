import HealthKit
import Observation
import SwiftData
import UIKit

/// Keeps the daily summaries current with Apple Health. Every observed type has an observer query
/// with background delivery, so new Watch data wakes the app; each sync asks the anchored queries
/// what changed, recomputes the affected days off the main thread and saves them newest first, so a
/// long first sync shows today early and carries on where it stopped. Opening the app always syncs
/// too, because background wakes are an opportunity, not a promise. While the phone is locked,
/// Health data is unreadable, so a sync waits for the next unlock.
@MainActor
@Observable
final class HealthSync {
    static let shared = HealthSync()

    private(set) var status = "Not synced yet"
    private(set) var backgroundDelivery = "Not registered yet"
    /// Stored days, newest first, as far back as any score reads.
    private(set) var history: [DailyInputs] = []
    private(set) var profile = Profile()
    private(set) var isSyncing = false
    /// Rises every time `history` reloads, so screens recompute only then.
    private(set) var revision = 0

    /// Screens refresh after today and yesterday, then this often while a long sync runs.
    private static let daysPerReload = 7
    private let store = HealthCatalog.store
    private let state = SyncState()
    private var container: ModelContainer?
    private var observersStarted = false
    private var rerunRequested = false
    private var rereadRequested = false
    private var isDemo = false

    var lastSync: Date? { state.lastSync }
    /// Run after each sync that finishes, in the background too: the morning note's check.
    var afterSync: (@MainActor () async -> Void)?

    /// Called at every launch, including background launches with no scene: HealthKit only
    /// wakes the app for types with a running observer query.
    func start(container: ModelContainer) {
        self.container = container
        loadHistory()
        guard HKHealthStore.isHealthDataAvailable(), !observersStarted else { return }
        observersStarted = true
        for entry in HealthCatalog.observed {
            store.execute(Self.makeObserver(entry.type))
        }
        NotificationCenter.default.addObserver(
            forName: UIApplication.protectedDataDidBecomeAvailableNotification, object: nil, queue: .main
        ) { _ in
            Task { @MainActor in await HealthSync.shared.sync(reason: "phone unlocked") }
        }
        Task { await enableBackgroundDelivery() }
    }

    /// A demo launch: the seeded store's days and a fixed profile, with no HealthKit at all.
    func startDemo(container: ModelContainer, profile: Profile) {
        self.container = container
        self.profile = profile
        isDemo = true
        status = "Demo data"
        loadHistory()
    }

    func enableBackgroundDelivery() async {
        var failed: [String] = []
        for entry in HealthCatalog.observed {
            do {
                try await store.enableBackgroundDelivery(for: entry.type, frequency: entry.frequency)
            } catch {
                failed.append(entry.type.identifier)
            }
        }
        backgroundDelivery = failed.isEmpty
            ? "Registered for \(HealthCatalog.observed.count) types"
            : "Failed for \(failed.count) of \(HealthCatalog.observed.count) types"
    }

    /// Built outside the main actor: HealthKit calls the handler on its own queue. HealthKit
    /// expects `completion` once the work is done; it backs off if it is never called.
    nonisolated private static func makeObserver(_ type: HKSampleType) -> HKObserverQuery {
        HKObserverQuery(sampleType: type, predicate: nil) { _, completion, error in
            guard error == nil else { completion(); return }
            Task { @MainActor in
                if UIApplication.shared.applicationState == .background { ProbeLog.recordBackgroundWake() }
                await HealthSync.shared.sync(reason: "Health update")
                completion()
            }
        }
    }

    /// Syncs now, or once more after the sync already running, so overlapping wakes never run
    /// two syncs at the same time. `rereading` reads every type again from the start date: after
    /// a restore, or once Health answers changed, when anchors would skip days.
    func sync(reason: String, rereading: Bool = false) async {
        guard let container, !isDemo else { return }
        if rereading { rereadRequested = true }
        if isSyncing {
            rerunRequested = true
            return
        }
        isSyncing = true
        defer { isSyncing = false }
        repeat {
            rerunRequested = false
            await runOnce(reason: reason, context: container.mainContext)
        } while rerunRequested
    }

    private func runOnce(reason: String, context: ModelContext) async {
        if rereadRequested {
            state.forgetAnchors()
            rereadRequested = false
        }
        guard UIApplication.shared.isProtectedDataAvailable else {
            status = "Waiting for the phone to unlock"
            return
        }
        let summaries = SummaryStore(context: context)
        let today = Day(.now)
        let epoch = state.epoch()
        let firstDay = Day(epoch)
        do {
            for entry in HealthCatalog.observed {
                let change = try await HealthChanges.read(entry.type, since: epoch, anchor: state.anchor(for: entry.type), store: store)
                // A deletion carries no date, so the recent fortnight is recomputed.
                let fortnight = change.hasDeletions ? (0..<14).map { today.adding(days: -$0) } : []
                // The days are kept before the anchor moves, so an interrupted sync loses none.
                state.pendingDays = state.pendingDays.union(change.days).union(fortnight)
                if let anchor = change.anchor { state.setAnchor(anchor, for: entry.type) }
            }
            profile = try await HealthReader.profile(store: store)
            let dirty = state.pendingDays.union(try summaries.outdatedDays()).union([today, today.adding(days: -1)])
            let days = dirty.filter { $0 >= firstDay && $0 <= today }.sorted(by: >)
            state.pendingDays = Set(days)
            for (index, day) in days.enumerated() {
                status = "Reading day \(index + 1) of \(days.count)"
                try summaries.save(try await HealthReader.inputs(day, store: store))
                state.pendingDays.remove(day)
                if days.count > 2, index % Self.daysPerReload == 1 { loadHistory() }
            }
            status = "Reading weights from other apps"
            let since = Calendar.current.date(byAdding: .day, value: -HealthWeightStore.days, to: .now) ?? epoch
            try HealthWeightStore(context: context).replace(with: try await HealthReader.otherWeights(since: since, store: store))
            state.markSynced()
            status = "Synced \(days.count) day\(days.count == 1 ? "" : "s") (\(reason))"
            loadHistory()
            await afterSync?()
        } catch let error as HKError where error.code == .errorDatabaseInaccessible {
            status = "Waiting for the phone to unlock"
        } catch {
            status = "Sync failed: \(error.localizedDescription)"
        }
    }

    /// Up to `days` stored days, newest first, decoded off the main thread: for a year of Trends.
    func longHistory(_ days: Int) async -> [DailyInputs] {
        guard let container else { return [] }
        let rows: [Data]
        do {
            rows = try SummaryStore(context: container.mainContext).recentRows(limit: days)
        } catch {
            status = "Reading stored days failed: \(error.localizedDescription)"
            return []
        }
        return await Task.detached(priority: .userInitiated) { SummaryStore.decode(rows) }.value
    }

    /// Keeps the last history it read when a read fails, and says so in the sync status.
    private func loadHistory() {
        guard let container else { return }
        do {
            history = try SummaryStore(context: container.mainContext).recent(limit: ScoreHistory.span)
        } catch {
            status = "Reading stored days failed: \(error.localizedDescription)"
        }
        revision += 1
    }
}
