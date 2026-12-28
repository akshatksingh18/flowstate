import Foundation

/// The planning rules around a session: which workout of the split comes next, how long it
/// takes, each exercise's planned sets and rest, what the next set's fields offer, and the
/// week's count. Pure.
enum LiftPlan {
    /// Seconds a set takes when estimating a session, besides its rest.
    static let setSeconds = 40
    /// How far the rest timer's buttons move it.
    static let restStep: TimeInterval = 15

    /// How far the session's + and − move a load with no weights of your own chosen (`LiftGear`).
    static func loadStep(_ unit: LoadUnit) -> Double {
        switch unit {
        case .lb: 5
        case .kg: 2.5
        }
    }

    /// How far − and + move a set's reps, or a timed set's seconds.
    static func repStep(_ mode: LoadMode) -> Int { mode == .timed ? 5 : 1 }

    /// One step of reps or seconds more or fewer, never below one.
    static func stepped(reps: Int, up: Bool, mode: LoadMode = .total) -> Int {
        max(1, reps + (up ? repStep(mode) : -repStep(mode)))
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

    /// Minutes for the workout: its planned sets at `setSeconds` plus each one's rest; a superset
    /// rests once a round, the longer of its two rests.
    static func minutes(_ split: LiftSplit) -> Int {
        let list = split.exercises
        let seconds = list.enumerated().reduce(0) { total, item in
            let (index, exercise) = item
            var rest = exercise.rest
            if let partner = Superset.partner(of: exercise, in: list), let other = list.firstIndex(where: { $0.id == partner.id }) {
                rest = index < other ? 0 : max(rest, partner.rest)
            }
            return total + exercise.sets * (setSeconds + rest)
        }
        return max(1, Int((Double(seconds) / 60).rounded()))
    }

    /// A short session's lengths to choose from, minutes.
    static let shortChoices = [20, 30, 40]

    enum Fit: Equatable {
        case full, shorter(Int)

        var limit: Int? {
            if case .shorter(let value) = self { return value }
            return nil
        }
    }

    /// Never round a deadline up or recommend a slot whose first set won't fit.
    static func fit(_ split: LiftSplit, from start: Date, by deadline: Date, timing: RoutineTiming? = nil) -> Fit? {
        let available = Int(deadline.timeIntervalSince(start) / 60)
        guard available > 0, !split.exercises.isEmpty else { return nil }
        if (timing?.minutes ?? minutes(split)) <= available { return .full }
        guard let cap = shortChoices.last(where: { $0 <= available }),
              let plan = short(split, minutes: timing?.budget(cap) ?? cap) else { return nil }
        var preview = split
        preview.exercises = split.exercises.prefix(plan.kept).map { exercise in
            var result = exercise
            result.targetSets = min(plan.setsEach, exercise.sets)
            return result
        }
        guard minutes(preview) <= (timing?.budget(cap) ?? cap) else { return nil }
        return .shorter(cap)
    }

    /// Sets for each exercise of a short session: a third of the volume kept strength and size for
    /// 16 weeks in younger adults (PubMed 21131862).
    static let shortSets = 2

    struct Short: Equatable {
        let setsEach: Int
        /// The split's exercises left out for today.
        let skipped: [UUID]
        let kept: Int
    }

    /// The split's first exercises at `shortSets` sets each (one each when a single exercise at two
    /// doesn't fit), as many as fit `minutes`; nil when the whole workout already fits. A third of the
    /// volume kept strength and size for 16 weeks in younger adults (PubMed 21131862).
    static func short(_ split: LiftSplit, minutes: Int) -> Short? {
        guard Self.minutes(split) > minutes, !split.exercises.isEmpty else { return nil }
        for each in [shortSets, 1] {
            var kept = split.exercises.map { exercise -> LiftSplit.Exercise in
                var exercise = exercise
                exercise.targetSets = min(exercise.sets, each)
                return exercise
            }
            func fits() -> Bool { Self.minutes(LiftSplit(id: split.id, name: split.name, exercises: kept)) <= minutes }
            while kept.count > 1, !fits() { kept.removeLast() }
            if fits() || each == 1 {
                let ids = Set(kept.map(\.id))
                return Short(setsEach: each, skipped: split.exercises.map(\.id).filter { !ids.contains($0) }, kept: kept.count)
            }
        }
        return nil
    }

    /// The split exercise a session exercise came from.
    static func source(_ exercise: LiftExercise, in split: LiftSplit?) -> LiftSplit.Exercise? {
        guard let id = exercise.splitExerciseID else { return nil }
        return split?.exercises.first { $0.id == id }
    }

    static func rest(_ exercise: LiftExercise, in split: LiftSplit?) -> Int {
        source(exercise, in: split)?.rest ?? LiftSplit.defaultRest(name: exercise.name, muscles: exercise.muscles)
    }

    /// The rest after a set: none while its superset partner still has this round to do, else the
    /// longer of the pair's rests. `done` is the exercise as it stands after the set.
    static func restAfter(_ done: LiftExercise, in workout: LiftWorkout, split: LiftSplit?, planned: (LiftExercise) -> Int) -> Int {
        guard let partner = Superset.partner(of: done, in: workout.exercises) else { return rest(done, in: split) }
        if partner.working.count < done.working.count && partner.working.count < planned(partner) { return 0 }
        return max(rest(done, in: split), rest(partner, in: split))
    }

    /// How much lighter a drop set goes.
    static let dropShare = 0.2

    /// A drop set's load: about `dropShare` lighter, rounded to one that can be loaded, at least
    /// one step lighter and never below zero.
    static func dropLoad(from load: Double, unit: LoadUnit, mode: LoadMode = .platesPerSide, gear: LiftGear = LiftGear()) -> Double {
        min(gear.rounded(load * (1 - dropShare), mode: mode, unit: unit), gear.stepped(load, up: false, mode: mode, unit: unit))
    }

    /// The exercise whose next set is open: one being dropped; else, in a superset, the side with
    /// fewer sets done (the first in the list on a tie); else the one logged last while it has
    /// sets left; else the first that does.
    static func current(_ workout: LiftWorkout, dropping: UUID? = nil, planned: (LiftExercise) -> Int) -> UUID? {
        if let dropping, workout.exercises.contains(where: { $0.id == dropping }) { return dropping }
        let available = workout.sessionOrder.filter { $0.working.count < planned($0) && workout.stoppedIDs?.contains($0.id) != true }
        guard let first = available.first else { return nil }
        let firstGroup = workout.groupIDs(first)
        let open = workout.isLater(first) ? available.filter { firstGroup.contains($0.id) } : available.filter { !workout.isLater($0) }
        guard let newest = workout.newestSet?.exercise else { return open.first?.id }
        if let partner = Superset.partner(of: newest, in: workout.exercises) {
            let pair = workout.exercises.filter { $0.id == newest.id || $0.id == partner.id }
            let side = pair.filter { side in open.contains { $0.id == side.id } }
                .min { $0.working.count < $1.working.count }
            if let side { return side.id }
        }
        return (open.first { $0.id == newest.id } ?? open.first)?.id
    }

    /// The reps an exercise aims for: its split exercise's, else its own.
    static func repRange(_ exercise: LiftExercise, in split: LiftSplit?) -> RepRange? {
        guard let source = source(exercise, in: split) else { return exercise.repRange }
        return source.repRange
    }

    /// Sets planned for an exercise, warm-ups aside, never fewer than already logged.
    static func plannedSets(_ exercise: LiftExercise, in split: LiftSplit?, last: LiftExercise?) -> Int {
        let planned = source(exercise, in: split)?.sets ?? exercise.plannedSets ?? last?.working.count ?? LiftSplit.defaultSets
        return max(planned, exercise.working.count)
    }

    static func plannedSets(_ workout: LiftWorkout, in split: LiftSplit?, last: (LiftExercise) -> LiftExercise?) -> Int {
        workout.exercises.reduce(0) { $0 + plannedSets($1, in: split, last: last($1)) }
    }

    /// What the next set's fields show greyed: the set before it today, else last time's first set.
    /// With a rep range, the first set adds reps before load: last time's load with one more step of reps, up
    /// to the top, or once every planned set reached the top, the next load at the bottom
    /// (`RepRange.aim`). A warm-up offers last time's same one, else the one before it.
    static func suggestion(_ exercise: LiftExercise, last: LiftExercise?, warmUp: Bool = false,
                           range: RepRange? = nil, planned: Int = 0, gear: LiftGear = LiftGear()) -> (load: Double, reps: Int)? {
        if warmUp {
            let next = exercise.warmUps.count
            let past = last?.warmUps ?? []
            if past.indices.contains(next) { return (past[next].load, past[next].reps) }
            if past.isEmpty, warmUpShares.indices.contains(next),
               let working = suggestion(exercise, last: last, range: range, planned: planned, gear: gear)?.load,
               let load = warmUpLoad(working, share: warmUpShares[next], exercise, gear: gear) {
                return (load, warmUpReps)
            }
            return exercise.warmUps.last.map { ($0.load, $0.reps) }
        }
        if let set = exercise.working.last { return (set.load, set.reps) }
        guard let last, let first = last.working.first else { return nil }
        guard let range else { return (first.load, first.reps) }
        switch range.aim(today: [], last: last.working, planned: planned, unit: exercise.unit, mode: exercise.loadMode, gear: gear) {
        case .goUp(let next, _): return (next, range.low)
        case .reach: return (first.load, first.reps >= range.high ? first.reps : min(range.high, first.reps + repStep(exercise.loadMode)))
        }
    }

    /// The ramp offered when last time had no warm-ups: 6 reps at 40%, then 80% of the working
    /// load (Ribeiro 2020).
    static let warmUpShares = [0.4, 0.8]
    static let warmUpReps = 6

    /// `share` of the working load in the exercise's own terms: with plates per side the bar
    /// counts in the whole; nil for added weight, where the load is not what is lifted.
    static func warmUpLoad(_ working: Double, share: Double, _ exercise: LiftExercise, gear: LiftGear = LiftGear()) -> Double? {
        func rounded(_ value: Double) -> Double { gear.rounded(value, mode: exercise.loadMode, unit: exercise.unit) }
        switch exercise.loadMode {
        case .addedWeight, .timed: return nil
        case .platesPerSide:
            let bar = LiftPlates.bar(exercise.unit)
            return rounded((share * (working * 2 + bar) - bar) / 2)
        case .perHand, .stack, .weightLoaded, .total: return rounded(share * working)
        }
    }

    /// The button that logs the planned sets left at once, "Log the 3 sets left as shown"; nil with
    /// fewer than 2 left, where Log set does the same.
    static func setsLeftTitle(_ left: Int) -> String? {
        left >= 2 ? "Log the \(left) sets left as shown" : nil
    }

    /// Logs `count` straight sets at one load and reps, for sets done as planned but not logged one
    /// by one; none is a warm-up or a drop set.
    static func logSetsLeft(_ workout: inout LiftWorkout, exerciseID: UUID, count: Int, reps: Int, load: Double,
                            sides: SideReps? = nil, at date: Date) throws -> [LiftSet] {
        try (0..<max(0, count)).map { _ in try workout.addSet(to: exerciseID, reps: reps, load: load, at: date, sides: sides) }
    }

    /// The same set of last time: warm-ups against warm-ups, the rest against the rest.
    static func lastTime(_ set: LiftSet, of exercise: LiftExercise, last: LiftExercise?) -> LiftSet? {
        let mine = set.isWarmUp ? exercise.warmUps : exercise.working
        let past = (set.isWarmUp ? last?.warmUps : last?.working) ?? []
        guard let index = mine.firstIndex(where: { $0.id == set.id }), past.indices.contains(index) else { return nil }
        return past[index]
    }

    /// Seconds of rest left at `now`; zero once it has run out.
    static func restLeft(endsAt: Date?, now: Date) -> TimeInterval {
        guard let endsAt else { return 0 }
        return max(0, endsAt.timeIntervalSince(now))
    }

    /// The rest moved by its buttons, in the session or on the lock screen; nil when that ends it.
    /// More rest once it has run out counts from now: iOS can leave the lock screen's buttons as they were.
    static func movedRest(ends: Date, length: Int, by seconds: TimeInterval, now: Date) -> (ends: Date, length: Int)? {
        let moved = (seconds > 0 ? max(ends, now) : ends).addingTimeInterval(seconds)
        return moved > now ? (moved, max(1, length + Int(seconds))) : nil
    }

    /// How long a rest keeps counting past its end: longer than this is a break, not rest.
    static let restOverLimit: TimeInterval = 15 * 60

    /// Seconds since the rest ran out, from its end up to `restOverLimit`; nil before it ends,
    /// after the limit, or with no rest.
    static func restOver(endsAt: Date?, now: Date) -> TimeInterval? {
        guard let endsAt else { return nil }
        let over = now.timeIntervalSince(endsAt)
        return over >= 0 && over <= restOverLimit ? over : nil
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
        var places: [String: Int] = [:]
        var result: [LiftSplit.Exercise] = []
        /// Adds a new one, or fills what the first left open.
        func add(_ exercise: LiftSplit.Exercise) {
            let key = [LiftName.key(exercise.name), exercise.loadMode.rawValue, exercise.unit.rawValue, LiftName.key(exercise.equipmentNote)]
                .joined(separator: "|")
            guard !exercise.name.isEmpty else { return }
            if let place = places[key] {
                result[place].repRange = result[place].repRange ?? exercise.repRange
                result[place].muscles = result[place].muscles ?? exercise.muscles
                result[place].perSide = result[place].perSide ?? exercise.perSide
            } else {
                places[key] = result.count
                result.append(exercise)
            }
        }
        for workout in workouts.sorted(by: { $0.startedAt > $1.startedAt }) {
            for exercise in workout.exercises {
                add(LiftSplit.Exercise(name: exercise.name, loadMode: exercise.loadMode, unit: exercise.unit,
                                       equipmentNote: exercise.equipmentNote, repRange: exercise.repRange, muscles: exercise.muscles,
                                       perSide: exercise.perSide))
            }
        }
        for exercise in splits.flatMap(\.exercises) {
            add(LiftSplit.Exercise(name: exercise.name, loadMode: exercise.loadMode, unit: exercise.unit,
                                   equipmentNote: exercise.equipmentNote, repRange: exercise.repRange, muscles: exercise.muscles,
                                   perSide: exercise.perSide))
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

/// A session-only copy. Existing IDs preserve previous sets, notes and progression.
struct SessionChoice: Equatable {
    let split: LiftSplit
    let minutes: Int?
    let preview: [LiftSplit.Exercise]
    let omitted: [String]
    let sets: Int?
    let dumbbells: Bool

    let timing: RoutineTiming

    init(_ original: LiftSplit, preferences: Preferences, day: Day, finished: [LiftWorkout] = []) {
        let use = preferences.sessionDay == day && preferences.sessionSplit == original.id
        let style = preferences.style(on: day)
        var limited = use ? preferences.sessionDumbbells == true : style == .travel
        let limit = use ? preferences.sessionMinutes : (style == .busy ? 20 : nil)
        var working = original
        if limited {
            working.exercises = original.exercises.filter { exercise in
                let name = (exercise.name + " " + exercise.equipmentNote).lowercased()
                return (exercise.loadMode == .perHand && !name.contains("kettlebell")) || name.contains("dumbbell")
                    || name.split(separator: " ").contains("db")
            }
            Superset.tidy(&working.exercises)
            if !use && working.exercises.isEmpty {
                working = original
                limited = false
            }
        }
        let estimate = RoutineTiming(working, finished: finished, now: day.adding(days: 1).start())
        timing = estimate
        let short = limit.flatMap { LiftPlan.short(working, minutes: estimate.budget($0)) }
        let kept = working.exercises.filter { !(short?.skipped.contains($0.id) ?? false) }
        let ids = Set(kept.map(\.id))
        omitted = original.exercises.filter { !ids.contains($0.id) }.map(\.name)
        dumbbells = limited
        split = working
        preview = kept
        sets = short?.setsEach
        minutes = limit
    }

    var detail: String {
        let count = preview.count == 1 ? "1 exercise" : "\(preview.count) exercises"
        if preview.isEmpty { return "No matching exercises" }
        let length = timing.typical ?? "\(timing.minutes) min"
        if let minutes, minutes < timing.minutes {
            return "\(minutes) min · \(count)" + (timing.typical.map { " · Full: \($0.lowercased())" } ?? "")
        }
        return "\(length) · \(count)"
    }
}
