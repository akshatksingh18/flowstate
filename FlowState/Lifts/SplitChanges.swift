import Foundation

/// How a session differed from its split workout, and that workout with the chosen differences kept
/// (Bevel's Update Template). Only exercises, their places and set counts change: the next session
/// already starts from last time's loads. A short session's caps and skips are left out, as they
/// were meant for that day only. Pure.
enum SplitChanges {
    enum Kind: Equatable {
        /// Done in place of the split's exercise `splitExerciseID`, named `planned`.
        case swapped(splitExerciseID: UUID, planned: String)
        /// A different number of straight sets than the `planned` ones.
        case sets(splitExerciseID: UUID, planned: Int)
        /// Not in the split; kept after the split exercise `after`, or first when nil.
        case added(after: UUID?)
        /// In the split but not done.
        case skipped(splitExerciseID: UUID)
    }

    struct Change: Equatable, Identifiable {
        let id: String
        let kind: Kind
        let name: String
        /// The straight sets the split would plan once kept.
        let sets: Int
        /// The exercise as done, for a swap or an addition.
        let exercise: LiftExercise?
        /// The summary's switch starts on for swaps and extra sets, the usual reasons to change a
        /// split; off for one-off additions, skips and fewer sets.
        let keptByDefault: Bool
    }

    /// The differences between `workout` (finished, or a preview of finishing) and `split`, in the
    /// session's order, skipped exercises last. Empty when the session didn't come from `split`.
    static func compute(_ workout: LiftWorkout, split: LiftSplit) -> [Change] {
        guard workout.splitID == split.id else { return [] }
        let short = workout.setsEach != nil
        let byID = Dictionary(uniqueKeysWithValues: split.exercises.map { ($0.id, $0) })
        let done = workout.exercises.filter { !$0.working.isEmpty }
        var claimed = Set<UUID>()
        var anchor: UUID?
        var changes: [Change] = []

        for exercise in done {
            let count = exercise.working.count
            if let linked = exercise.splitExerciseID, let source = byID[linked], !claimed.contains(linked) {
                claimed.insert(linked)
                anchor = linked
                if LiftName.key(exercise.name) != LiftName.key(source.name) {
                    changes.append(swap(exercise, for: source, sets: short ? source.sets : count))
                } else if !short, count != source.sets {
                    changes.append(Change(id: "sets-\(linked)", kind: .sets(splitExerciseID: linked, planned: source.sets), name: exercise.name,
                                          sets: count, exercise: nil, keptByDefault: count > source.sets))
                }
                continue
            }
            if let planned = exercise.insteadOf,
               let source = split.exercises.first(where: { !claimed.contains($0.id) && LiftName.key($0.name) == LiftName.key(planned) }) {
                claimed.insert(source.id)
                anchor = source.id
                changes.append(swap(exercise, for: source, sets: short ? source.sets : count))
                continue
            }
            changes.append(Change(id: "add-\(exercise.id)", kind: .added(after: anchor), name: exercise.name, sets: count,
                                  exercise: exercise, keptByDefault: false))
        }

        if !short {
            for source in split.exercises where !claimed.contains(source.id) {
                changes.append(Change(id: "skip-\(source.id)", kind: .skipped(splitExerciseID: source.id), name: source.name,
                                      sets: 0, exercise: nil, keptByDefault: false))
            }
        }
        return changes
    }

    private static func swap(_ exercise: LiftExercise, for source: LiftSplit.Exercise, sets: Int) -> Change {
        Change(id: "swap-\(source.id)", kind: .swapped(splitExerciseID: source.id, planned: source.name), name: exercise.name,
               sets: sets, exercise: exercise, keptByDefault: true)
    }

    /// `split` with `changes` kept. A swapped exercise keeps its place, rest and superset; an
    /// added one goes after the exercise it followed, while the workout has room.
    static func apply(_ changes: [Change], to split: LiftSplit) -> LiftSplit {
        var result = split
        func index(_ id: UUID) -> Int? { result.exercises.firstIndex { $0.id == id } }

        for change in changes {
            switch change.kind {
            case .sets(let id, _):
                if let at = index(id) { result.exercises[at].targetSets = change.sets }
            case .swapped(let id, _):
                guard let at = index(id), let done = change.exercise else { continue }
                let old = result.exercises[at]
                result.exercises[at] = LiftSplit.Exercise(id: old.id, name: done.name, loadMode: done.loadMode, unit: done.unit,
                                                          equipmentNote: done.equipmentNote, targetSets: change.sets,
                                                          restSeconds: old.restSeconds, repRange: done.repRange,
                                                          muscles: done.muscles, pair: old.pair)
            case .added, .skipped:
                continue
            }
        }

        // Additions before removals, so an exercise added after a removed one finds its place.
        var lastAdded: [UUID?: UUID] = [:]
        for change in changes {
            guard case .added(let after) = change.kind, let done = change.exercise,
                  result.exercises.count < LiftSplit.maxExercises else { continue }
            let added = LiftSplit.Exercise(name: done.name, loadMode: done.loadMode, unit: done.unit, equipmentNote: done.equipmentNote,
                                           targetSets: change.sets, repRange: done.repRange, muscles: done.muscles)
            let before = lastAdded[after] ?? after
            let at = before.flatMap(index).map { $0 + 1 } ?? (after == nil ? 0 : result.exercises.count)
            result.exercises.insert(added, at: at)
            lastAdded[after] = added.id
        }

        let removed = Set(changes.compactMap { change -> UUID? in
            if case .skipped(let id) = change.kind { return id }
            return nil
        })
        result.exercises.removeAll { removed.contains($0.id) }
        Superset.tidy(&result.exercises)
        return result
    }
}
