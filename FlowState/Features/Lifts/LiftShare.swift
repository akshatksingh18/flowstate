import Foundation

/// A lift session as a shared image: each exercise's sets and best set, then the session's length,
/// sets and records. Pure.
enum LiftShare {
    static func card(_ workout: LiftWorkout, minutes: Int, records: Int, calendar: Calendar = .current) -> ShareCard {
        let done = workout.exercises.filter { !$0.working.isEmpty }
        let shown = done.count > ShareCard.maximumLines ? Array(done.prefix(ShareCard.maximumLines - 1)) : done
        var lines = shown.map { exercise in
            let best = LiftProgress.bestSet(exercise.working).map { set in
                LiftText.set(set, mode: exercise.loadMode) + (set.load > 0 ? " \(exercise.unit.rawValue)" : "")
            }
            return ShareCard.Line(label: exercise.name,
                                  value: [LiftText.count(exercise.working.count, "set", "sets"), best].compactMap { $0 }.joined(separator: " · "))
        }
        if done.count > shown.count { lines.append(ShareCard.Line(label: "and \(done.count - shown.count) more", value: "")) }
        var foot = "\(minutes) min · \(LiftText.count(workout.setCount, "set", "sets"))"
        if records > 0 { foot += " · \(LiftText.count(records, "record", "records"))" }
        let day = Day(workout.startedAt, calendar: calendar)
        return ShareCard(title: "\(workout.splitName ?? "Session") · \(Format.shortDate(day, calendar: calendar))", lines: lines, foot: foot)
    }
}
