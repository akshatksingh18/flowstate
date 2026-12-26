import Foundation

/// A lift session as a shared image: each exercise's sets and best set (a barbell's whole weight), then the session's length,
/// sets and records. Pure.
enum LiftShare {
    static func card(_ workout: LiftWorkout, minutes: Int, records: Int, calendar: Calendar = .current) -> ShareCard {
        let done = workout.exercises.filter { !$0.working.isEmpty }
        let shown = done.count > ShareCard.maximumLines ? Array(done.prefix(ShareCard.maximumLines - 1)) : done
        var lines = shown.map { exercise in
            let best = LiftProgress.bestSet(exercise.working, mode: exercise.loadMode).map { set in bestText(set, exercise) }
            return ShareCard.Line(label: exercise.name,
                                  value: [LiftText.count(exercise.working.count, "set", "sets"), best].compactMap { $0 }.joined(separator: " · "))
        }
        if done.count > shown.count { lines.append(ShareCard.Line(label: "and \(done.count - shown.count) more", value: "")) }
        var foot = "\(minutes) min · \(LiftText.count(workout.setCount, "set", "sets"))"
        if records > 0 { foot += " · \(LiftText.count(records, "record", "records"))" }
        let day = Day(workout.startedAt, calendar: calendar)
        return ShareCard(title: "\(workout.splitName ?? "Session") · \(Format.shortDate(day, calendar: calendar))", lines: lines, foot: foot)
    }

    /// A best set as someone without the log reads it: a barbell's whole weight, not one side's
    /// plates, and dumbbells marked as each.
    static func bestText(_ set: LiftSet, _ exercise: LiftExercise) -> String {
        let load = exercise.loadMode == .platesPerSide ? StrengthTrend.wholeLoad(set.load, exercise) ?? set.load : set.load
        let mode: LoadMode = exercise.loadMode == .platesPerSide ? .total : exercise.loadMode
        var text = LiftText.set(load: load, repsText: LiftText.reps(set), mode: mode)
        if load > 0 { text += " \(exercise.unit.rawValue)" + (exercise.loadMode == .perHand ? " each" : "") }
        return text
    }
}
