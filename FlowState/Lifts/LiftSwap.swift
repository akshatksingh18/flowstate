import Foundation

/// What can stand in for an exercise today: ones done before that work the same main muscle, not
/// already in the workout, newest first, each with its own last time.
enum LiftSwap {
    static let limit = 8

    struct Choice: Equatable {
        let exercise: LiftSplit.Exercise
        /// The newest finished session it compares with; nil when not done yet.
        let last: LiftProgress.Session?
        var preferred = false
    }

    /// The choices for `exercise` in `workout`; empty when its main muscle isn't known.
    static func choices(for exercise: LiftExercise, in workout: LiftWorkout, splits: [LiftSplit], finished: [LiftWorkout]) -> [Choice] {
        let book = MuscleBook(splits: splits, finished: finished)
        let main = (exercise.muscles ?? book.work(exercise.name))?.main.first
        let present = Set(workout.exercises.map { LiftName.key($0.name) } + [exercise.insteadOf].compactMap { $0.map(LiftName.key) })
        // Count only swaps that survived undo and resulted in work, once per session.
        let original = LiftName.key(exercise.insteadOf ?? exercise.name)
        var counts: [String: Int] = [:]
        var rank: [String] = []
        func key(_ name: String, _ mode: LoadMode, _ unit: LoadUnit, _ setup: String) -> String {
            [LiftName.key(name), mode.rawValue, unit.rawValue, LiftName.key(setup)].joined(separator: "|")
        }
        for session in finished.filter({ !$0.isActive }).sorted(by: { $0.startedAt > $1.startedAt }).prefix(60) {
            var counted = Set<String>()
            for done in session.exercises where done.insteadOf.map(LiftName.key) == original && !done.working.isEmpty {
                guard !present.contains(LiftName.key(done.name)) else { continue }
                let id = key(done.name, done.loadMode, done.unit, done.equipmentNote)
                if counted.insert(id).inserted {
                    if counts[id] == nil { rank.append(id) }
                    counts[id, default: 0] += 1
                }
            }
        }
        let winner = rank.filter { counts[$0, default: 0] >= 2 }.max { counts[$0, default: 0] < counts[$1, default: 0] }
        func preferred(_ item: LiftSplit.Exercise) -> Bool {
            winner == key(item.name, item.loadMode, item.unit, item.equipmentNote)
        }
        var seen: Set<String> = []
        return LiftPlan.doneBefore(finished, splits: splits)
            .sorted { preferred($0) && !preferred($1) }
            .filter { candidate in
                let key = LiftName.key(candidate.name)
                guard !present.contains(key), preferred(candidate) || (main != nil && (candidate.muscles ?? book.work(candidate.name))?.main.first == main),
                      seen.insert(key).inserted else { return false }
                return true
            }
            .prefix(limit)
            .map { candidate in
                let probe = LiftExercise(name: candidate.name, loadMode: candidate.loadMode, unit: candidate.unit,
                                         equipmentNote: candidate.equipmentNote)
                return Choice(exercise: candidate, last: LiftProgress.history(of: probe, in: finished).first, preferred: preferred(candidate))
            }
    }
}
