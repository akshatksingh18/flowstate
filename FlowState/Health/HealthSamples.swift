import HealthKit

/// Quantity samples as plain values. Once a workout is a few months old, Apple Health merges its
/// samples (heart rate, distance, energy) into ones that hold many entries, so a merged sample is
/// read entry by entry.
enum HealthSamples {
    static func values(_ samples: [HKQuantitySample], _ unit: HKUnit, _ store: HKHealthStore) async throws -> [TimedValue] {
        var values: [TimedValue] = []
        values.reserveCapacity(samples.count)
        for sample in samples {
            guard sample.count > 1 else {
                values.append(value(sample, unit))
                continue
            }
            let descriptor = HKQuantitySeriesSampleQueryDescriptor(
                predicate: .quantitySample(type: sample.quantityType, predicate: HKQuery.predicateForObject(with: sample.uuid))
            )
            var entries: [TimedValue] = []
            for try await entry in descriptor.results(for: store) {
                entries.append(TimedValue(
                    start: entry.dateInterval.start, end: entry.dateInterval.end, value: entry.quantity.doubleValue(for: unit)
                ))
            }
            values += entries.isEmpty ? [value(sample, unit)] : entries
        }
        return values.sorted { $0.start < $1.start }
    }

    private static func value(_ sample: HKQuantitySample, _ unit: HKUnit) -> TimedValue {
        TimedValue(start: sample.startDate, end: sample.endDate, value: sample.quantity.doubleValue(for: unit))
    }

    /// `interval` in parts of at most `length` seconds, so a dense type is read a part at a time.
    static func slices(_ interval: DateInterval, length: TimeInterval) -> [DateInterval] {
        guard length > 0, interval.duration > 0 else { return [] }
        return stride(from: 0, to: interval.duration, by: length).map { offset in
            DateInterval(
                start: interval.start.addingTimeInterval(offset),
                end: min(interval.start.addingTimeInterval(offset + length), interval.end)
            )
        }
    }
}
