import HealthKit

/// Reads Apple's cardio fitness (VO2 max), heart-rate recovery and walking heart rate when the Fitness page
/// opens. Read, never stored: Health stays the source.
enum FitnessReader {
    static let vo2Unit = HKUnit(from: "ml/kg*min")
    private static let bpm = HKUnit.count().unitDivided(by: .minute())

    struct Readings: Equatable, Sendable {
        var vo2Max: [FitnessPoint] = []
        var recovery: [FitnessPoint] = []
        /// Apple's daily average heart rate while walking.
        var walking: [FitnessPoint] = []
    }

    /// Each series since `start`, oldest first.
    static func read(since start: Date, store: HKHealthStore = HealthCatalog.store) async throws -> Readings {
        Readings(
            vo2Max: try await points(.vo2Max, unit: vo2Unit, since: start, store: store),
            recovery: try await points(.heartRateRecoveryOneMinute, unit: bpm, since: start, store: store),
            walking: try await points(.walkingHeartRateAverage, unit: bpm, since: start, store: store)
        )
    }

    private static func points(_ id: HKQuantityTypeIdentifier, unit: HKUnit, since start: Date,
                               store: HKHealthStore) async throws -> [FitnessPoint] {
        let window = HKQuery.predicateForSamples(withStart: start, end: nil, options: [])
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.quantitySample(type: HKQuantityType(id), predicate: window)],
            sortDescriptors: [SortDescriptor(\.startDate)]
        )
        return try await descriptor.result(for: store).map {
            FitnessPoint(date: $0.startDate, value: $0.quantity.doubleValue(for: unit))
        }
    }
}
