import Foundation

/// Correcting a finished session, and logging one that was never recorded. The editor works on a
/// copy; nothing is saved until `checked(now:)` passes it.
extension LiftWorkout {
    enum EditProblem: Error, Equatable {
        case noSets, noLength, inFuture
    }

    /// A finished session to fill in: the split's exercises, or none, with no sets yet.
    static func past(split: LiftSplit?, startedAt: Date, minutes: Int) -> LiftWorkout {
        var workout = split.map { LiftWorkout(split: $0, startedAt: startedAt) } ?? LiftWorkout(startedAt: startedAt)
        workout.plannedMinutes = nil
        workout.endedAt = startedAt.addingTimeInterval(TimeInterval(minutes) * 60)
        return workout
    }

    /// Moves the session to a new start and length. Its sets move with it, squeezed in proportion
    /// when it gets shorter than they need.
    mutating func reschedule(startedAt start: Date, length: TimeInterval) {
        let old = startedAt
        let last = exercises.flatMap(\.sets).map { $0.completedAt.timeIntervalSince(old) }.max() ?? 0
        let scale = last > length && last > 0 ? length / last : 1
        for exercise in exercises.indices {
            for set in exercises[exercise].sets.indices {
                let offset = exercises[exercise].sets[set].completedAt.timeIntervalSince(old)
                exercises[exercise].sets[set].completedAt = start.addingTimeInterval(offset * scale)
            }
        }
        startedAt = start
        endedAt = start.addingTimeInterval(length)
    }

    /// Adds a set that was done but not logged, timed halfway to whatever came after it.
    @discardableResult
    mutating func insertSet(in exerciseID: UUID, reps: Int, load: Double, warmUp: Bool = false, sides: SideReps? = nil) throws -> LiftSet {
        try Self.validate(reps: sides?.fewer ?? reps, load: load)
        guard let index = exercises.firstIndex(where: { $0.id == exerciseID }) else { throw Failure.exerciseNotFound }
        let before = exercises[...index].flatMap(\.sets).map(\.completedAt).max() ?? startedAt
        let next = exercises.flatMap(\.sets).map(\.completedAt).filter { $0 > before }.min()
        let after = max(next ?? endedAt ?? before, before)
        let set = LiftSet(reps: reps, load: load, completedAt: before.addingTimeInterval(after.timeIntervalSince(before) / 2),
                          warmUp: warmUp, drop: false, sides: sides)
        exercises[index].sets.append(set)
        return set
    }

    /// Adds an exercise that was done but not logged, last in the session.
    @discardableResult
    mutating func insertExercise(_ choice: LiftSplit.Exercise) throws -> UUID {
        let exercise = LiftExercise(name: choice.name, loadMode: choice.loadMode, unit: choice.unit, equipmentNote: choice.equipmentNote,
                                    muscles: choice.muscles, repRange: choice.repRange, perSide: choice.perSide)
        guard !exercise.name.isEmpty else { throw Failure.emptyName }
        exercises.append(exercise)
        return exercise.id
    }

    /// Takes an exercise and its sets out of the session.
    mutating func dropExercise(_ exerciseID: UUID) {
        exercises.removeAll { $0.id == exerciseID }
        Superset.tidy(&exercises)
    }

    /// Takes a set out, keeping its exercise in the editor even when it was the last one.
    mutating func dropSet(_ setID: UUID, from exerciseID: UUID) {
        guard let index = exercises.firstIndex(where: { $0.id == exerciseID }) else { return }
        exercises[index].sets.removeAll { $0.id == setID }
    }

    /// Spaces the sets evenly over the session, in order: a session logged from memory has no real
    /// times, and its calories read the gaps between sets.
    mutating func spreadSets() {
        guard let endedAt else { return }
        let step = endedAt.timeIntervalSince(startedAt) / Double(exercises.reduce(0) { $0 + $1.sets.count } + 1)
        var place = 0.0
        for exercise in exercises.indices {
            for set in exercises[exercise].sets.indices {
                place += 1
                exercises[exercise].sets[set].completedAt = startedAt.addingTimeInterval(step * place)
            }
        }
    }

    /// The session as it is saved: exercises with no sets left out. Throws what stops it.
    func checked(now: Date) throws -> LiftWorkout {
        var result = self
        result.exercises.removeAll { $0.sets.isEmpty }
        Superset.tidy(&result.exercises)
        guard !result.exercises.isEmpty else { throw EditProblem.noSets }
        guard let endedAt, endedAt > startedAt else { throw EditProblem.noLength }
        guard endedAt <= now else { throw EditProblem.inFuture }
        return result
    }
}

extension LiftWorkout.EditProblem: LocalizedError {
    var errorDescription: String? {
        switch self {
        case .noSets: "Add at least one set. A session with no sets isn't kept."
        case .noLength: "The session needs a length."
        case .inFuture: "The session would end in the future. Pick an earlier start or a shorter length."
        }
    }
}
