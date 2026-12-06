import CoreLocation
import HealthKit

/// Reads one workout's samples (distance, heart rate, route) from Apple Health when its page
/// opens. Read, never stored: Health stays the source.
enum WorkoutDetailReader {
    private static let bpm = HKUnit.count().unitDivided(by: .minute())

    /// The workout's distance, heart rate, route, steps and effort; empty parts when Health has none.
    static func detail(_ record: WorkoutRecord, store: HKHealthStore = HealthCatalog.store) async throws -> WorkoutDetail {
        guard let workout = try await workout(record, store) else { return WorkoutDetail() }
        return WorkoutDetail(
            distance: try await distance(workout, store),
            heartRate: try await heartRate(workout, store),
            route: try await route(workout, store),
            steps: try await steps(workout, store),
            // Effort is an extra: a failed read leaves it out rather than the whole page.
            effort: try? await effort(workout, store),
            recovery: try? await recovery(workout, store)
        )
    }

    /// Distance series for several runs, for best efforts; a run Health no longer has is left out.
    static func distances(_ records: [WorkoutRecord], store: HKHealthStore = HealthCatalog.store) async throws -> [(WorkoutRecord, [DistancePoint])] {
        var result: [(WorkoutRecord, [DistancePoint])] = []
        for record in records {
            guard let workout = try await workout(record, store) else { continue }
            result.append((record, try await distance(workout, store)))
        }
        return result
    }

    private static func workout(_ record: WorkoutRecord, _ store: HKHealthStore) async throws -> HKWorkout? {
        let window = HKQuery.predicateForSamples(
            withStart: record.start, end: record.end, options: [.strictStartDate, .strictEndDate]
        )
        let descriptor = HKSampleQueryDescriptor(predicates: [.workout(window)], sortDescriptors: [])
        return try await descriptor.result(for: store).first {
            $0.startDate == record.start && $0.workoutActivityType.rawValue == record.activity
        }
    }

    /// Samples inside the workout from the device that recorded it, so a phone's overlapping
    /// samples don't double the distance.
    private static func samples(_ id: HKQuantityTypeIdentifier, _ workout: HKWorkout, _ store: HKHealthStore) async throws -> [HKQuantitySample] {
        let window = HKQuery.predicateForSamples(withStart: workout.startDate, end: workout.endDate, options: [.strictStartDate])
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.quantitySample(type: HKQuantityType(id), predicate: window)],
            sortDescriptors: [SortDescriptor(\.startDate)]
        )
        let source = workout.sourceRevision.source
        let fromWatch = HealthCatalog.isWatch(workout)
        return try await descriptor.result(for: store).filter {
            fromWatch ? HealthCatalog.isWatch($0) : $0.sourceRevision.source == source
        }
    }

    private static func distance(_ workout: HKWorkout, _ store: HKHealthStore) async throws -> [DistancePoint] {
        var total = 0.0
        var points = [DistancePoint(time: workout.startDate, metres: 0)]
        let parts = try await HealthSamples.values(samples(.distanceWalkingRunning, workout, store), .meter(), store)
        for part in parts {
            total += part.value
            points.append(DistancePoint(time: min(part.end, workout.endDate), metres: total))
        }
        return points.count > 1 ? points : []
    }

    /// The steps inside the workout from the device that recorded it; nil with none.
    private static func steps(_ workout: HKWorkout, _ store: HKHealthStore) async throws -> Double? {
        let parts = try await HealthSamples.values(samples(.stepCount, workout, store), .count(), store)
        let total = parts.reduce(0) { $0 + $1.value }
        return total > 0 ? total : nil
    }

    /// Your own effort rating if you gave one on the Watch, else the Watch's estimate; nil with neither.
    private static func effort(_ workout: HKWorkout, _ store: HKHealthStore) async throws -> WorkoutEffort? {
        let related = HKQuery.predicateForWorkoutEffortSamplesRelated(workout: workout, activity: nil)
        for (id, isEstimate) in [(HKQuantityTypeIdentifier.workoutEffortScore, false), (.estimatedWorkoutEffortScore, true)] {
            let descriptor = HKSampleQueryDescriptor(
                predicates: [.quantitySample(type: HKQuantityType(id), predicate: related)],
                sortDescriptors: [SortDescriptor(\.startDate, order: .reverse)],
                limit: 1
            )
            if let sample = try await descriptor.result(for: store).first {
                return WorkoutEffort(value: sample.quantity.doubleValue(for: .appleEffortScore()), isEstimate: isEstimate)
            }
        }
        return nil
    }

    /// The one-minute recovery the Watch recorded nearest the workout's end.
    private static func recovery(_ workout: HKWorkout, _ store: HKHealthStore) async throws -> Double? {
        let window = HKQuery.predicateForSamples(withStart: workout.endDate.addingTimeInterval(-5 * 60),
                                                 end: workout.endDate.addingTimeInterval(30 * 60), options: [])
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.quantitySample(type: HKQuantityType(.heartRateRecoveryOneMinute), predicate: window)],
            sortDescriptors: [SortDescriptor(\.startDate)]
        )
        let end = workout.endDate
        return try await descriptor.result(for: store)
            .min { abs($0.startDate.timeIntervalSince(end)) < abs($1.startDate.timeIntervalSince(end)) }?
            .quantity.doubleValue(for: bpm)
    }

    private static func heartRate(_ workout: HKWorkout, _ store: HKHealthStore) async throws -> [HeartRateSample] {
        try await HealthSamples.values(samples(.heartRate, workout, store), bpm, store).map {
            HeartRateSample(time: $0.start, bpm: $0.value, end: $0.end)
        }
    }

    private static func route(_ workout: HKWorkout, _ store: HKHealthStore) async throws -> [RoutePoint] {
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.workoutRoute(HKQuery.predicateForObjects(from: workout))],
            sortDescriptors: [SortDescriptor(\.startDate)]
        )
        var points: [RoutePoint] = []
        for route in try await descriptor.result(for: store) {
            for try await location in HKWorkoutRouteQueryDescriptor(route).results(for: store) {
                points.append(RoutePoint(
                    latitude: location.coordinate.latitude, longitude: location.coordinate.longitude, time: location.timestamp,
                    altitude: location.verticalAccuracy >= 0 ? location.altitude : nil
                ))
            }
        }
        return points
    }
}
