import Foundation
import HealthKit
import Observation

/// Asks for Health access, for Today's Connect Apple Health and the diagnostic screen: asks for every read and write type in `HealthCatalog`, shows the
/// latest value of the core types and proves a write round-trips. Background delivery and daily
/// summaries belong to `HealthSync`. It reports what happened and never fills a gap with a guess.
@MainActor
@Observable
final class HealthProbe {
    struct Row: Identifiable, Equatable {
        var id: String { title }
        let title: String
        let value: String
        let detail: String
    }

    static let shared = HealthProbe()

    let isAvailable = HKHealthStore.isHealthDataAvailable()
    private(set) var authorization = "Not requested yet"
    /// Whether Health has never been asked, so Today offers to connect it.
    private(set) var isUnasked = false
    /// Whether Health was asked before but a type added since (daylight) hasn't been, so Today offers it.
    private(set) var hasNewTypes = false
    private(set) var rows: [Row] = []
    private(set) var writeResult = "Not tried yet"
    private(set) var backgroundWakes = 0
    private(set) var lastBackgroundWake: Date?
    private(set) var isBusy = false

    private let store = HealthCatalog.store

    // MARK: Access

    /// Asks for access, then syncs. Returns what went wrong, if anything did.
    @discardableResult
    func requestAccess() async -> String? {
        guard isAvailable else {
            authorization = "Apple Health is not available on this device"
            return authorization
        }
        do {
            try await store.requestAuthorization(toShare: HealthCatalog.shareTypes, read: HealthCatalog.readTypes)
            await HealthSync.shared.enableBackgroundDelivery()
            await HealthSync.shared.sync(reason: "access granted", rereading: true)
            await HealthWriteBack.shared.flush()
            await refresh()
            return nil
        } catch {
            authorization = "Request failed: \(error.localizedDescription)"
            return authorization
        }
    }

    // MARK: Reading

    func refresh() async {
        guard isAvailable else { return }
        isBusy = true
        defer { isBusy = false }
        isUnasked = Self.isUnasked(HealthCatalog.shareTypes.map { store.authorizationStatus(for: $0) })
        // Health keeps the answers between launches, so they are read again, not remembered.
        authorization = Self.accessText(HealthCatalog.shareTypes.map { (Self.name(of: $0), store.authorizationStatus(for: $0)) })
        do {
            let status = try await store.statusForAuthorizationRequest(toShare: HealthCatalog.shareTypes, read: HealthCatalog.readTypes)
            hasNewTypes = !isUnasked && status == .shouldRequest
        } catch {
            hasNewTypes = false
            authorization = "Checking Health access failed: \(error.localizedDescription)"
        }
        let bpm = HKUnit.count().unitDivided(by: .minute())
        rows = [
            await latest(.heartRate, title: "Heart rate", unit: bpm, format: "%.0f bpm"),
            await latest(.heartRateVariabilitySDNN, title: "HRV (SDNN)", unit: .secondUnit(with: .milli), format: "%.0f ms"),
            await latest(.restingHeartRate, title: "Resting heart rate", unit: bpm, format: "%.0f bpm"),
            await latest(.bodyMass, title: "Body weight", unit: .gramUnit(with: .kilo), format: "%.1f kg"),
            await stepsToday(),
            await sleepLastDay(),
            await latestWorkout(),
        ]
        backgroundWakes = ProbeLog.wakeCount()
        lastBackgroundWake = ProbeLog.lastWake()
    }

    private func latest(_ id: HKQuantityTypeIdentifier, title: String, unit: HKUnit, format: String) async -> Row {
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.quantitySample(type: HKQuantityType(id))],
            sortDescriptors: [SortDescriptor(\.endDate, order: .reverse)],
            limit: 1
        )
        do {
            guard let sample = try await descriptor.result(for: store).first else { return Self.empty(title) }
            return Row(
                title: title,
                value: String(format: format, sample.quantity.doubleValue(for: unit)),
                detail: "\(Self.relative(sample.endDate)) · \(sample.sourceRevision.source.name)"
            )
        } catch {
            return Row(title: title, value: "Error", detail: error.localizedDescription)
        }
    }

    private func stepsToday() async -> Row {
        let title = "Steps today"
        let today = HKQuery.predicateForSamples(withStart: Calendar.current.startOfDay(for: .now), end: .now)
        let descriptor = HKStatisticsQueryDescriptor(
            predicate: .quantitySample(type: HKQuantityType(.stepCount), predicate: today),
            options: .cumulativeSum
        )
        do {
            guard let sum = try await descriptor.result(for: store)?.sumQuantity() else { return Self.empty(title) }
            return Row(
                title: title,
                value: String(format: "%.0f", sum.doubleValue(for: .count())),
                detail: "Statistics query, iPhone and Watch deduplicated"
            )
        } catch {
            return Row(title: title, value: "Error", detail: error.localizedDescription)
        }
    }

    private func sleepLastDay() async -> Row {
        let title = "Sleep, last 24 h"
        let window = HKQuery.predicateForSamples(withStart: Date.now.addingTimeInterval(-86_400), end: .now)
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.categorySample(type: HKCategoryType(.sleepAnalysis), predicate: window)],
            sortDescriptors: [SortDescriptor(\.startDate)]
        )
        do {
            let asleep = try await descriptor.result(for: store).filter { sample in
                guard let stage = HKCategoryValueSleepAnalysis(rawValue: sample.value) else { return false }
                return HKCategoryValueSleepAnalysis.allAsleepValues.contains(stage)
            }
            guard !asleep.isEmpty else { return Self.empty(title) }
            // Watch stages never overlap each other; mixing sources would double count.
            let watch = asleep.filter { $0.sourceRevision.productType?.hasPrefix("Watch") == true }
            let used = watch.isEmpty ? asleep : watch
            let seconds = used.reduce(0) { $0 + $1.endDate.timeIntervalSince($1.startDate) }
            return Row(
                title: title,
                value: Self.duration(seconds),
                detail: "\(used.count) asleep samples from \(watch.isEmpty ? "all sources, may overlap" : "the Watch")"
            )
        } catch {
            return Row(title: title, value: "Error", detail: error.localizedDescription)
        }
    }

    private func latestWorkout() async -> Row {
        let title = "Latest workout"
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.workout()],
            sortDescriptors: [SortDescriptor(\.endDate, order: .reverse)],
            limit: 1
        )
        do {
            guard let workout = try await descriptor.result(for: store).first else { return Self.empty(title) }
            return Row(
                title: title,
                value: "\(Self.activityName(workout.workoutActivityType)), \(Self.duration(workout.duration))",
                detail: "\(Self.relative(workout.endDate)) · \(workout.sourceRevision.source.name)"
            )
        } catch {
            return Row(title: title, value: "Error", detail: error.localizedDescription)
        }
    }

    // MARK: Writing

    /// Saves a 70 kg body-weight sample, reads it back by its ID, then deletes it, so the probe
    /// proves write access without leaving test data in Apple Health.
    func writeTestWeight() async {
        let type = HKQuantityType(.bodyMass)
        guard store.authorizationStatus(for: type) == .sharingAuthorized else {
            writeResult = "Write access to body weight is not granted"
            return
        }
        let sample = HKQuantitySample(
            type: type,
            quantity: HKQuantity(unit: .gramUnit(with: .kilo), doubleValue: 70),
            start: .now,
            end: .now,
            metadata: ["FlowStateProbe": true]
        )
        do {
            try await store.save(sample)
            let readBack = try await HKSampleQueryDescriptor(
                predicates: [.quantitySample(type: type, predicate: HKQuery.predicateForObject(with: sample.uuid))],
                sortDescriptors: []
            ).result(for: store)
            try await store.delete(sample)
            writeResult = readBack.isEmpty
                ? "Saved, but it did not read back; deleted it"
                : "Saved a 70 kg test weight, read it back and deleted it"
        } catch {
            writeResult = "Failed: \(error.localizedDescription)"
        }
    }

    // MARK: Helpers

    private static func empty(_ title: String) -> Row {
        Row(title: title, value: "No data", detail: "None recorded, or read access not granted")
    }

    private static func name(of type: HKSampleType) -> String {
        switch type.identifier {
        case HKQuantityTypeIdentifier.bodyMass.rawValue: "Body weight"
        case HKQuantityTypeIdentifier.dietaryEnergyConsumed.rawValue: "Food energy"
        case HKQuantityTypeIdentifier.dietaryProtein.rawValue: "Protein"
        case HKQuantityTypeIdentifier.dietaryCarbohydrates.rawValue: "Carbs"
        case HKQuantityTypeIdentifier.dietaryFatTotal.rawValue: "Fat"
        case HKQuantityTypeIdentifier.dietaryFiber.rawValue: "Fiber"
        case HKQuantityTypeIdentifier.dietaryCaffeine.rawValue: "Caffeine"
        case HKQuantityTypeIdentifier.dietaryWater.rawValue: "Water"
        case HKObjectType.workoutType().identifier: "Workouts"
        default: type.identifier
        }
    }

    nonisolated static func isUnasked(_ statuses: [HKAuthorizationStatus]) -> Bool {
        !statuses.isEmpty && statuses.allSatisfy { $0 == .notDetermined }
    }

    /// The write answers, or "Not requested yet" while every type is unasked.
    nonisolated static func accessText(_ statuses: [(name: String, status: HKAuthorizationStatus)]) -> String {
        guard statuses.contains(where: { $0.status != .notDetermined }) else { return "Not requested yet" }
        let write = statuses.map { "\($0.name) \(describe($0.status))" }.sorted().joined(separator: ", ")
        return "Answered. Write: \(write). iOS never reports read access; it shows as data below."
    }

    nonisolated private static func describe(_ status: HKAuthorizationStatus) -> String {
        switch status {
        case .sharingAuthorized: "allowed"
        case .sharingDenied: "denied"
        case .notDetermined: "not asked"
        @unknown default: "unknown"
        }
    }

    private static func activityName(_ type: HKWorkoutActivityType) -> String {
        switch type {
        case .running: "Run"
        case .walking: "Walk"
        case .hiking: "Hike"
        case .cycling: "Ride"
        case .traditionalStrengthTraining, .functionalStrengthTraining: "Strength"
        case .highIntensityIntervalTraining: "HIIT"
        default: "Activity \(type.rawValue)"
        }
    }

    private static func relative(_ date: Date) -> String {
        date.formatted(.relative(presentation: .named))
    }

    private static func duration(_ seconds: TimeInterval) -> String {
        Duration.seconds(seconds).formatted(.units(allowed: [.hours, .minutes], width: .abbreviated))
    }
}
