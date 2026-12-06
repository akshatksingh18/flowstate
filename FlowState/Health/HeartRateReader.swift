import HealthKit

/// Reads the Watch's heart rate over a stretch (a night on Sleep, a lift session on its summary) when
/// the page opens. Read, never stored.
enum HeartRateReader {
    private static let bpm = HKUnit.count().unitDivided(by: .minute())

    static func read(_ window: DateInterval, store: HKHealthStore = HealthCatalog.store) async throws -> [HeartRateSample] {
        let predicate = HKQuery.predicateForSamples(withStart: window.start, end: window.end, options: [.strictStartDate])
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.quantitySample(type: HKQuantityType(.heartRate), predicate: predicate)],
            sortDescriptors: [SortDescriptor(\.startDate)]
        )
        let watch = try await descriptor.result(for: store).filter { HealthCatalog.isWatch($0) }
        return try await HealthSamples.values(watch, bpm, store).map { HeartRateSample(time: $0.start, bpm: $0.value, end: $0.end) }
    }
}
