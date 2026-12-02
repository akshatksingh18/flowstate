import Foundation

/// What can stand in for an exercise today: ones done before that work the same main muscle, not
/// already in the workout, newest first, each with its own last time.
enum LiftSwap {
    static let limit = 8

    struct Choice: Equatable {
        let exercise: LiftSplit.Exercise
        /// The newest finished session it compares with; nil when not done yet.
        let last: LiftProgress.Session?
    }

    /// The choices for `exercise` in `workout`; empty when its main muscle isn't known.
    static func choices(for exercise: LiftExercise, in workout: LiftWorkout, splits: [LiftSplit], finished: [LiftWorkout]) -> [Choice] {
        let book = MuscleBook(splits: splits, finished: finished)
        guard let main = (exercise.muscles ?? book.work(exercise.name))?.main.first else { return [] }
        let present = Set(workout.exercises.map { LiftName.key($0.name) } + [exercise.insteadOf].compactMap { $0.map(LiftName.key) })
        var seen: Set<String> = []
        return LiftPlan.doneBefore(finished, splits: splits)
            .filter { candidate in
                let key = LiftName.key(candidate.name)
                guard !present.contains(key), (candidate.muscles ?? book.work(candidate.name))?.main.first == main,
                      seen.insert(key).inserted else { return false }
                return true
            }
            .prefix(limit)
            .map { candidate in
                let probe = LiftExercise(name: candidate.name, loadMode: candidate.loadMode, unit: candidate.unit,
                                         equipmentNote: candidate.equipmentNote)
                return Choice(exercise: candidate, last: LiftProgress.history(of: probe, in: finished).first)
            }
    }
}
