import Foundation

/// How far a run may go past your recent longest. In 5,205 runners, a run 10–30% longer than the
/// longest of the 30 days before came with 1.64 times the injury rate; weekly totals didn't
/// predict it (10.1136/bjsports-2024-109380). Rules: scores.md. Pure.
enum RunJump {
    static let days = 30
    /// A run this share past the longest is a jump.
    static let step = 0.10

    struct Longest: Equatable {
        let metres: Double
        let day: Day
        /// The distance the next run can go while staying within `step`.
        var limit: Double { metres * (1 + RunJump.step) }
    }

    /// The longest run that started in the `days` days before `date`; nil without one.
    static func longest(_ runs: [(day: Day, record: WorkoutRecord)], before date: Date) -> Longest? {
        let start = date.addingTimeInterval(-Double(days) * 86_400)
        return runs.filter { $0.record.isRun && $0.record.start >= start && $0.record.start < date }
            .compactMap { run in run.record.distance.map { Longest(metres: $0, day: run.day) } }
            .filter { $0.metres > 0 }
            .max { $0.metres < $1.metres }
    }

    /// How far `run` went past the longest of the 30 days before it, as a share; nil under `step`
    /// or without an earlier run.
    static func jump(_ run: WorkoutRecord, runs: [(day: Day, record: WorkoutRecord)]) -> (share: Double, longest: Longest)? {
        guard run.isRun, let metres = run.distance, let longest = longest(runs, before: run.start) else { return nil }
        let share = metres / longest.metres - 1
        return share >= step ? (share, longest) : nil
    }

    /// Every run in `history`, with its day.
    static func runs(_ history: [DailyInputs]) -> [(day: Day, record: WorkoutRecord)] {
        history.flatMap { inputs in inputs.workouts.filter(\.isRun).map { (inputs.day, $0) } }
    }
}
