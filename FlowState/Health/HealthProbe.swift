import Foundation
import HealthKit
import Observation

/// Phase 1 HealthKit probe: asks for the read and write access FlowState will need, shows the
/// latest value of each type, proves a write round-trips and registers background delivery for
/// heart rate. It reports what happened and never fills a gap with a guess.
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

    static let readTypes: Set<HKObjectType> = [
        HKQuantityType(.heartRate),
        HKQuantityType(.heartRateVariabilitySDNN),
        HKQuantityType(.restingHeartRate),
        HKQuantityType(.stepCount),
        HKQuantityType(.bodyMass),
        HKCategoryType(.sleepAnalysis),
        HKObjectType.workoutType(),
    ]

    static let shareTypes: Set<HKSampleType> = [
        HKQuantityType(.dietaryEnergyConsumed),
        HKQuantityType(.bodyMass),
    ]

    let isAvailable = HKHealthStore.isHealthDataAvailable()
    private(set) var authorization = "Not requested yet"
    private(set) var rows: [Row] = []
    private(set) var writeResult = "Not tried yet"
    private(set) var backgroundResult = "Not registered yet"
    private(set) var backgroundWakes = 0
    private(set) var lastBackgroundWake: Date?
    private(set) var isBusy = false

    private let store = HKHealthStore()
    private var observerStarted = false

    // MARK: Access

    func requestAccess() async {
        guard isAvailable else {
            authorization = "Apple Health is not available on this device"
            return
        }
        do {
            try await store.requestAuthorization(toShare: Self.shareTypes, read: Self.readTypes)
            let write = Self.shareTypes
                .map { "\(Self.name(of: $0)) \(Self.describe(store.authorizationStatus(for: $0)))" }
                .sorted()
                .joined(separator: ", ")
            authorization = "Answered. Write: \(write). iOS never reports read access; it shows as data below."
            await enableBackgroundDelivery()
            await refresh()
        } catch {
            authorization = "Request failed: \(error.localizedDescription)"
        }
    }

    // MARK: Background delivery

    /// HealthKit wakes the app only for types with a live observer query, so this runs at every
    /// launch, including background launches.
    func startBackgroundObserver() {
        guard isAvailable, !observerStarted else { return }
        observerStarted = true
        store.execute(Self.makeHeartRateObserver())
        Task { await enableBackgroundDelivery() }
    }

    private func enableBackgroundDelivery() async {
        do {
            try await store.enableBackgroundDelivery(for: HKQuantityType(.heartRate), frequency: .hourly)
            backgroundResult = "Registered for heart rate, at most hourly"
        } catch {
            backgroundResult = "Failed: \(error.localizedDescription)"
        }
    }

    /// Built outside the main actor: HealthKit calls the handler on its own queue.
    nonisolated private static func makeHeartRateObserver() -> HKObserverQuery {
        HKObserverQuery(sampleType: HKQuantityType(.heartRate), predicate: nil) { _, completion, error in
            if error == nil { ProbeLog.recordBackgroundWake() }
            completion()
        }
    }

    // MARK: Reading

    func refresh() async {
        guard isAvailable else { return }
        isBusy = true
        defer { isBusy = false }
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
        default: type.identifier
        }
    }

    private static func describe(_ status: HKAuthorizationStatus) -> String {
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
