import Foundation

/// The planning rules around a session: which workout of the split comes next, how long it
/// takes, each exercise's planned sets and rest, what the next set's fields offer, and the
/// week's count. Pure.
enum LiftPlan {
    /// Seconds a set takes when estimating a session, besides its rest.
    static let setSeconds = 40
    /// How far the rest timer's buttons move it.
    static let restStep: TimeInterval = 15

    /// How far the session's + and − move a load: the smallest usual jump.
    static func loadStep(_ unit: LoadUnit) -> Double {
        switch unit {
        case .lb: 5
        case .kg: 2.5
        }
    }

    /// The load one step up or down, never below zero.
    static func stepped(load: Double, unit: LoadUnit, up: Bool) -> Double {
        max(0, load + (up ? loadStep(unit) : -loadStep(unit)))
    }

    /// One rep more or fewer, never below one.
    static func stepped(reps: Int, up: Bool) -> Int {
        max(1, reps + (up ? 1 : -1))
    }

    /// The split's workouts in rotation order: by position, then by creation.
    static func ordered(_ splits: [LiftSplit]) -> [LiftSplit] {
        splits.sorted { a, b in
            switch (a.position, b.position) {
            case let (x?, y?) where x != y: x < y
            case (_?, nil): true
            case (nil, _?): false
            default: a.createdAt < b.createdAt
            }
        }
    }

    /// The workout after the one most recently finished, wrapping round; the first when none was.
    static func next(_ ordered: [LiftSplit], finished: [LiftWorkout]) -> LiftSplit? {
        let ids = ordered.map(\.id)
        guard let last = finished.filter({ !$0.isActive }).sorted(by: { $0.startedAt > $1.startedAt })
            .first(where: { workout in workout.splitID.map { ids.contains($0) } ?? false }),
            let index = ids.firstIndex(where: { $0 == last.splitID })
        else { return ordered.first }
        return ordered[(index + 1) % ordered.count]
    }

    /// The newest finished session of this workout.
    static func lastDone(_ split: LiftSplit, finished: [LiftWorkout]) -> LiftWorkout? {
        finished.filter { !$0.isActive && $0.splitID == split.id }.max { $0.startedAt < $1.startedAt }
    }

    /// Minutes for the workout: its planned sets at `setSeconds` plus each one's rest.
    static func minutes(_ split: LiftSplit) -> Int {
        let seconds = split.exercises.reduce(0) { $0 + $1.sets * (setSeconds + $1.rest) }
        return max(1, Int((Double(seconds) / 60).rounded()))
    }

    /// The split exercise a session exercise came from.
    static func source(_ exercise: LiftExercise, in split: LiftSplit?) -> LiftSplit.Exercise? {
        guard let id = exercise.splitExerciseID else { return nil }
        return split?.exercises.first { $0.id == id }
    }

    static func rest(_ exercise: LiftExercise, in split: LiftSplit?) -> Int {
        source(exercise, in: split)?.rest ?? LiftSplit.defaultRest
    }

    /// Sets planned for an exercise, never fewer than already logged.
    static func plannedSets(_ exercise: LiftExercise, in split: LiftSplit?, last: LiftExercise?) -> Int {
        let planned = source(exercise, in: split)?.sets ?? last?.sets.count ?? LiftSplit.defaultSets
        return max(planned, exercise.sets.count)
    }

    static func plannedSets(_ workout: LiftWorkout, in split: LiftSplit?, last: (LiftExercise) -> LiftExercise?) -> Int {
        workout.exercises.reduce(0) { $0 + plannedSets($1, in: split, last: last($1)) }
    }

    /// What the next set's fields show greyed: the set before it today, else the same set last
    /// time, else last time's last set.
    static func suggestion(_ exercise: LiftExercise, last: LiftExercise?) -> (load: Double, reps: Int)? {
        if let previous = exercise.sets.last { return (previous.load, previous.reps) }
        guard let last, !last.sets.isEmpty else { return nil }
        let set = last.sets.indices.contains(exercise.sets.count) ? last.sets[exercise.sets.count] : last.sets[last.sets.count - 1]
        return (set.load, set.reps)
    }

    /// Seconds of rest left at `now`; zero once it has run out.
    static func restLeft(endsAt: Date?, now: Date) -> TimeInterval {
        guard let endsAt else { return 0 }
        return max(0, endsAt.timeIntervalSince(now))
    }

    /// A session as it would be saved if finished now, for the summary before Done: empty
    /// exercises drop off, as `LiftWorkout.finish` does.
    static func preview(_ workout: LiftWorkout, at date: Date) -> LiftWorkout {
        var preview = workout
        preview.exercises.removeAll { $0.sets.isEmpty }
        if preview.endedAt == nil { preview.endedAt = max(date, workout.startedAt) }
        return preview
    }

    struct Week: Equatable {
        let sessions: Int
        let sets: Int
        let lastWeekSets: Int
        /// The workouts in the rotation, the week's target.
        let target: Int
    }

    /// Finished sessions and sets in the week holding `now`, against the same days of last week.
    static func week(_ finished: [LiftWorkout], splits: Int, now: Date, weekday: Int, calendar: Calendar) -> Week {
        let start = Day(now, calendar: calendar).weekStart(weekday: weekday, calendar: calendar).start(calendar: calendar)
        let lastStart = calendar.date(byAdding: .day, value: -7, to: start) ?? start
        let lastSameMoment = calendar.date(byAdding: .day, value: -7, to: now) ?? now
        let done = finished.filter { !$0.isActive }
        let thisWeek = done.filter { $0.startedAt >= start && $0.startedAt <= now }
        let lastWeek = done.filter { $0.startedAt >= lastStart && $0.startedAt <= lastSameMoment }
        return Week(sessions: thisWeek.count, sets: thisWeek.reduce(0) { $0 + $1.setCount },
                    lastWeekSets: lastWeek.reduce(0) { $0 + $1.setCount }, target: splits)
    }

    /// Exercises done before, one per name, load meaning, setup and unit, newest first; for
    /// the add-exercise search.
    static func doneBefore(_ workouts: [LiftWorkout], splits: [LiftSplit]) -> [LiftSplit.Exercise] {
        var seen: Set<String> = []
        var result: [LiftSplit.Exercise] = []
        func add(_ name: String, _ mode: LoadMode, _ unit: LoadUnit, _ note: String) {
            let key = [LiftName.key(name), mode.rawValue, unit.rawValue, LiftName.key(note)].joined(separator: "|")
            guard !name.isEmpty, seen.insert(key).inserted else { return }
            result.append(LiftSplit.Exercise(name: name, loadMode: mode, unit: unit, equipmentNote: note))
        }
        for workout in workouts.sorted(by: { $0.startedAt > $1.startedAt }) {
            for exercise in workout.exercises { add(exercise.name, exercise.loadMode, exercise.unit, exercise.equipmentNote) }
        }
        for split in splits {
            for exercise in split.exercises { add(exercise.name, exercise.loadMode, exercise.unit, exercise.equipmentNote) }
        }
        return result
    }

    /// The summary's word for today against last time.
    static func verdictLabel(_ versus: LiftProgress.VersusLast) -> String {
        if versus.incomparable == versus.compared { return "not comparable" }
        if versus.better > 0 && versus.worse > 0 { return "mixed" }
        switch versus.verdict {
        case .better: return "better"
        case .worse: return versus.repChange < 0 ? "fewer reps" : "lower"
        case .same, .incomparable: return "same"
        }
    }
}
