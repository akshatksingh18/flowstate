import HealthKit
import Observation
import SwiftData
import UIKit

/// Writes FlowState's own values (food entries, water, weight readings) to Apple Health and removes
/// them when they are deleted here. It runs after every save of the app's store, at each unlock
/// and when the app opens, and only writes fields the user allowed in the permission sheet.
/// Each value is replaced whole: its old samples are deleted by sync identifier, then the
/// current ones are saved, so an edit or a nutrient that became unknown never leaves a stale
/// sample. A field the user later turns off in Health keeps the samples it already has.
@MainActor
@Observable
final class HealthWriteBack {
    static let shared = HealthWriteBack()

    private(set) var status = "Nothing written yet"

    private let store = HealthCatalog.store
    private var container: ModelContainer?
    private var isFlushing = false
    private var rerunRequested = false

    func start(container: ModelContainer) {
        guard self.container == nil, HKHealthStore.isHealthDataAvailable() else { return }
        self.container = container
        for name in [ModelContext.didSave, UIApplication.protectedDataDidBecomeAvailableNotification] {
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { _ in
                Task { @MainActor in await HealthWriteBack.shared.flush() }
            }
        }
    }

    /// Writes everything pending, or once more after the flush already running. Its own saves
    /// trigger one extra pass, which finds nothing pending and stops.
    func flush() async {
        guard let container else { return }
        if isFlushing {
            rerunRequested = true
            return
        }
        isFlushing = true
        defer { isFlushing = false }
        repeat {
            rerunRequested = false
            await runOnce(container.mainContext)
        } while rerunRequested
    }

    private func runOnce(_ context: ModelContext) async {
        guard UIApplication.shared.isProtectedDataAvailable else {
            status = "Waiting for the phone to unlock"
            return
        }
        do {
            let removed = try await removeTombstoned(context)
            // A new HealthWritable kind is added to this list. Settings can turn either off; what is
            // already in Health stays, and deletes still follow.
            let preferences = try Preferences.load(context)
            var written = 0
            if preferences.writesFood {
                written += try await write(FoodEntry.self, context)
                written += try await write(WaterDrink.self, context)
            }
            if preferences.writesWeight { written += try await write(WeightReading.self, context) }
            if removed + written > 0 {
                status = "Wrote \(written), removed \(removed) at \(Date.now.formatted(date: .omitted, time: .shortened))"
            }
        } catch let error as HKError where error.code == .errorDatabaseInaccessible {
            status = "Waiting for the phone to unlock"
        } catch {
            status = "Health write failed: \(HealthProblem.words(error))"
        }
    }

    private func write<Value: HealthWritable>(_ type: Value.Type, _ context: ModelContext) async throws -> Int {
        let values = RecordStore<Value>(context: context)
        var written = 0
        for pending in try values.all() where pending.needsHealthWrite {
            // Kept pending until Health has been asked, so nothing logged before connecting is lost.
            if Self.mustWait(pending.healthSamples.map { store.authorizationStatus(for: $0.field.quantityType) }) { continue }
            try await remove(Value.syncIdentifiers(pending.id))
            let samples = pending.healthSamples.filter { isAuthorized($0.field) }.map(Self.quantitySample)
            if !samples.isEmpty { try await store.save(samples) }
            written += 1
            // The value may have changed or gone while Health was busy.
            guard var current = try values.value(pending.id) else {
                try RecordStore<HealthTombstone>(context: context).save(HealthTombstone(syncIdentifiers: Value.syncIdentifiers(pending.id)))
                continue
            }
            guard current.revision == pending.revision else { continue }
            current.healthRevision = pending.revision
            try values.save(current)
        }
        return written
    }

    private func removeTombstoned(_ context: ModelContext) async throws -> Int {
        let tombstones = RecordStore<HealthTombstone>(context: context)
        let all = try tombstones.all()
        for tombstone in all {
            try await remove(tombstone.syncIdentifiers)
            try tombstones.delete(tombstone.id)
        }
        return all.count
    }

    /// Deletes this app's samples carrying any of `syncIdentifiers`.
    private func remove(_ syncIdentifiers: [String]) async throws {
        let predicate = NSCompoundPredicate(andPredicateWithSubpredicates: [
            HKQuery.predicateForObjects(from: HKSource.default()),
            HKQuery.predicateForObjects(withMetadataKey: HKMetadataKeySyncIdentifier, allowedValues: syncIdentifiers),
        ])
        let fields = Set(syncIdentifiers.compactMap(HealthSample.field(of:)))
        for field in HealthField.allCases where fields.contains(field) && isAuthorized(field) {
            do {
                _ = try await store.deleteObjects(of: field.quantityType, predicate: predicate)
            } catch let error as HKError where error.code == .errorNoData {
                // Nothing was written for this field.
            }
        }
    }

    /// An entry waits while Health was never asked about one of its fields. A refusal is an answer:
    /// the entry goes out without that field.
    nonisolated static func mustWait(_ statuses: [HKAuthorizationStatus]) -> Bool { statuses.contains(.notDetermined) }

    private func isAuthorized(_ field: HealthField) -> Bool {
        store.authorizationStatus(for: field.quantityType) == .sharingAuthorized
    }

    static func quantitySample(_ sample: HealthSample) -> HKQuantitySample {
        var metadata: [String: Any] = [
            HKMetadataKeySyncIdentifier: sample.syncIdentifier,
            HKMetadataKeySyncVersion: sample.version,
        ]
        if let name = sample.foodName { metadata[HKMetadataKeyFoodType] = name }
        return HKQuantitySample(
            type: sample.field.quantityType,
            quantity: HKQuantity(unit: sample.field.unit, doubleValue: sample.value),
            start: sample.date, end: sample.date, metadata: metadata
        )
    }
}

extension HealthField {
    var quantityType: HKQuantityType { HKQuantityType(identifier) }

    var identifier: HKQuantityTypeIdentifier {
        switch self {
        case .energy: .dietaryEnergyConsumed
        case .protein: .dietaryProtein
        case .carbs: .dietaryCarbohydrates
        case .fat: .dietaryFatTotal
        case .fiber: .dietaryFiber
        case .caffeine: .dietaryCaffeine
        case .bodyMass: .bodyMass
        case .water: .dietaryWater
        }
    }

    var unit: HKUnit {
        switch self {
        case .energy: .kilocalorie()
        case .protein, .carbs, .fat, .fiber: .gram()
        case .caffeine: .gramUnit(with: .milli)
        case .bodyMass: .gramUnit(with: .kilo)
        case .water: .literUnit(with: .milli)
        }
    }
}

extension RecordStore where Value: HealthWritable {
    /// Deletes the value and, if Health ever received it, leaves a tombstone so its samples go too.
    func deleteRemovingFromHealth(_ id: UUID) throws {
        guard let value = try value(id) else { return }
        if value.healthRevision != nil {
            try RecordStore<HealthTombstone>(context: context).save(HealthTombstone(syncIdentifiers: Value.syncIdentifiers(id)))
        }
        try delete(id)
    }
}
