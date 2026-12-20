import Foundation

extension LiftWorkout {
    func groupIDs(_ exercise: LiftExercise) -> [UUID] {
        guard let other = Superset.partner(of: exercise, in: exercises) else { return [exercise.id] }
        return exercises.compactMap { $0.id == exercise.id || $0.id == other.id ? $0.id : nil }
    }

    func isLater(_ exercise: LiftExercise) -> Bool {
        laterIDs?.contains(exercise.id) == true
    }

    var sessionOrder: [LiftExercise] {
        guard let queue = laterIDs, !queue.isEmpty else { return exercises }
        return exercises.filter { !isLater($0) } + queue.compactMap { id in exercises.first { $0.id == id } }
    }

    mutating func queue(_ id: UUID, later: Bool) throws {
        guard isActive else { throw Failure.finished }
        guard let exercise = exercises.first(where: { $0.id == id }) else { throw Failure.exerciseNotFound }
        let ids = groupIDs(exercise)
        let reordered = (laterIDs ?? []).filter { !ids.contains($0) } + (later ? ids : [])
        laterIDs = reordered.isEmpty ? nil : reordered
    }

    mutating func skipRemaining(_ id: UUID) throws {
        guard isActive else { throw Failure.finished }
        guard let exercise = exercises.first(where: { $0.id == id }) else { throw Failure.exerciseNotFound }
        if exercise.sets.isEmpty { try skip(id) }
        else { stoppedIDs = (stoppedIDs ?? []).union([id]) }
        laterIDs?.removeAll { $0 == id }
    }

    /// Estimate from actual working-set intervals, ignoring long interruptions.
    func estimatedEnd(now: Date, restEnd: Date?, split: LiftSplit?, planned: (LiftExercise) -> Int) -> Date? {
        let times = exercises.flatMap { $0.working.map(\.completedAt) }.sorted()
        let gaps = zip(times.dropFirst(), times).map { $0.0.timeIntervalSince($0.1) }
        let intervals = gaps.filter { $0 >= 10 && $0 <= 600 }.sorted()
        var count = 0
        var seconds = 0.0
        for exercise in exercises where stoppedIDs?.contains(exercise.id) != true {
            let left = max(0, planned(exercise) - exercise.working.count)
            count += left
            let rest = LiftPlan.rest(exercise, in: split)
            seconds += Double(left * (LiftPlan.setSeconds + (exercise.pair == nil ? rest : rest / 2)))
        }
        guard count > 0 else { return nil }
        let pace = intervals.count >= 2 ? intervals[intervals.count / 2] : seconds / Double(count)
        return max(now, restEnd ?? now).addingTimeInterval(Double(LiftPlan.setSeconds) + Double(count - 1) * pace)
    }
}
