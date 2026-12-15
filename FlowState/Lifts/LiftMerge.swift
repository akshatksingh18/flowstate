import Foundation

/// Merging one exercise into another: every logged and planned instance of the first takes the
/// second's name and setup, so its history, records and trend join the second's. Only exercises
/// loaded the same way in the same unit merge, so no load changes meaning. Pure.
enum LiftMerge {
    enum Failure: Error, Equatable {
        case sameExercise
        case differentLoad
    }

    /// What makes two exercises one in the log (`LiftExercise.isComparable`).
    struct Identity: Equatable {
        let name: String
        let loadMode: LoadMode
        let unit: LoadUnit
        let equipmentNote: String

        init(_ exercise: LiftExercise) {
            self.init(name: exercise.name, loadMode: exercise.loadMode, unit: exercise.unit, equipmentNote: exercise.equipmentNote)
        }

        init(name: String, loadMode: LoadMode, unit: LoadUnit, equipmentNote: String = "") {
            self.name = name
            self.loadMode = loadMode
            self.unit = unit
            self.equipmentNote = equipmentNote
        }

        func matches(name other: String, loadMode otherMode: LoadMode, unit otherUnit: LoadUnit, equipmentNote otherNote: String) -> Bool {
            LiftName.key(name) == LiftName.key(other) && loadMode == otherMode && unit == otherUnit
                && LiftName.key(equipmentNote) == LiftName.key(otherNote)
        }

        func matches(_ exercise: LiftExercise) -> Bool {
            matches(name: exercise.name, loadMode: exercise.loadMode, unit: exercise.unit, equipmentNote: exercise.equipmentNote)
        }

        func matches(_ exercise: LiftSplit.Exercise) -> Bool {
            matches(name: exercise.name, loadMode: exercise.loadMode, unit: exercise.unit, equipmentNote: exercise.equipmentNote)
        }
    }

    /// The workouts and splits that change, each whole.
    struct Changes: Equatable {
        var workouts: [LiftWorkout] = []
        var splits: [LiftSplit] = []
        /// Sessions whose history moves to the target.
        var sessions: Int { workouts.count }
    }

    /// Checks the merge can happen.
    static func check(_ source: Identity, into target: Identity) throws {
        guard !source.matches(name: target.name, loadMode: target.loadMode, unit: target.unit,
                              equipmentNote: target.equipmentNote) else { throw Failure.sameExercise }
        guard source.loadMode == target.loadMode, source.unit == target.unit else { throw Failure.differentLoad }
    }

    /// Renames every instance of `source` to `target`, in sessions (and a swap's "instead of") and
    /// in split workouts. Sets, muscles, rep ranges and supersets stay as they were.
    static func merge(_ source: Identity, into target: Identity, workouts: [LiftWorkout], splits: [LiftSplit]) throws -> Changes {
        try check(source, into: target)
        var changes = Changes()
        for workout in workouts {
            var changed = workout
            var touched = false
            for index in changed.exercises.indices {
                if source.matches(changed.exercises[index]) {
                    changed.exercises[index].name = target.name
                    changed.exercises[index].equipmentNote = target.equipmentNote
                    touched = true
                }
                if let instead = changed.exercises[index].insteadOf, LiftName.key(instead) == LiftName.key(source.name) {
                    changed.exercises[index].insteadOf = target.name
                    touched = true
                }
            }
            if touched { changes.workouts.append(changed) }
        }
        for split in splits {
            var changed = split
            var touched = false
            for index in changed.exercises.indices where source.matches(changed.exercises[index]) {
                changed.exercises[index].name = target.name
                changed.exercises[index].equipmentNote = target.equipmentNote
                touched = true
            }
            if touched { changes.splits.append(changed) }
        }
        return changes
    }

    /// The note to keep: the target's, else the source's; both kept, target first, when they differ.
    static func note(source: String?, target: String?) -> String {
        let source = source?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let target = target?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if source.isEmpty || source == target { return target }
        if target.isEmpty { return source }
        return target + "\n\n" + source
    }
}

extension LiftMerge.Failure: LocalizedError {
    var errorDescription: String? {
        switch self {
        case .sameExercise: "That is the same exercise."
        case .differentLoad: "Only exercises logged the same way, in the same unit, can merge."
        }
    }
}
