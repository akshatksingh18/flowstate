import Foundation

/// The lift session Today offers: the split's next workout, while this week's sessions aren't all
/// done and none was finished today. Pure.
struct TodayNext: Equatable {
    let split: LiftSplit
    /// "5 exercises · about 52 min · last done Wednesday".
    let detail: String

    /// Nil without a split, during a session, or when there is nothing left to offer.
    static func make(
        splits: [LiftSplit], finished: [LiftWorkout], isLifting: Bool, now: Date, weekday: Int,
        calendar: Calendar = .current, locale: Locale = .current
    ) -> TodayNext? {
        let today = Day(now, calendar: calendar)
        let week = LiftPlan.week(finished, splits: splits.count, now: now, weekday: weekday, calendar: calendar)
        guard !isLifting, week.sessions < week.target,
              !finished.contains(where: { !$0.isActive && Day($0.startedAt, calendar: calendar) == today }),
              let next = LiftPlan.next(splits, finished: finished) else { return nil }
        let last = LiftPlan.lastDone(next, finished: finished)
            .map { "last done \(LiftText.when($0.startedAt, now: now, calendar: calendar, locale: locale))" } ?? "not done yet"
        let detail = [LiftText.count(next.exercises.count, "exercise", "exercises"), RoutineTiming(next, finished: finished, now: now).label, last]
        return TodayNext(split: next, detail: detail.joined(separator: " · "))
    }
}

/// A finished lift session, treadmill session or Health workout of one day. A strength workout
/// recorded over a lift session, or any workout over a treadmill session, is the same training, so it
/// gives the session its strain instead of a row. Logged sessions show their calories. Pure.
struct TodayDone: Equatable {
    /// `HKWorkoutActivityType` traditional and functional strength training.
    static let strength: Set<UInt> = [50, 20]

    /// "Push day", as the sentence names it.
    let name: String
    let label: String
    let sub: String
    let value: String?
    let unit: String?
    let start: Date

    /// Oldest first. `strain`'s workouts are in the same order as `workouts`.
    static func make(
        day: Day, finished: [LiftWorkout], workouts: [WorkoutRecord], strain: Strain?, treadmill: [TreadmillSession] = [],
        calories: [Energy.Session] = [], units: Units = Units(), calendar: Calendar = .current, locale: Locale = .current
    ) -> [TodayDone] {
        let sessions = finished.filter { !$0.isActive && Day($0.startedAt, calendar: calendar) == day }
        func kcal(_ id: UUID) -> String? {
            guard let session = calories.first(where: { $0.id == id }) else { return nil }
            if let low = session.low, let high = session.high {
                return "\(units.energyText(low, locale: locale))–\(units.energyText(high, locale: locale)) \(units.energyName)"
            }
            return "\(units.energyText(session.kilocalories, locale: locale)) \(units.energyName)"
        }
        let lines = WorkoutLine.lines(workouts, strain: strain, units: units, calendar: calendar)
        var covered: Set<Int> = []
        var rows: [TodayDone] = []
        for session in sessions {
            let match = workouts.indices.first { !covered.contains($0) && isSame(session, workouts[$0]) }
            if let match { covered.insert(match) }
            var parts = [LiftText.count(session.setCount, "set", "sets")]
            if let end = session.endedAt { parts.append("\(LiftText.minutes(from: session.startedAt, to: end)) min") }
            if let calories = kcal(session.id) { parts.append(calories) }
            let records = LiftProgress.records(in: session, earlier: finished).count
            let scored = match.flatMap { lines[$0].strain }
            let name = session.splitName ?? "Lift session"
            rows.append(TodayDone(
                name: name, label: name, sub: parts.joined(separator: " · "),
                value: records > 0 ? "\(records)" : scored.map { Format.number($0, digits: 1, locale: locale) },
                unit: records > 0 ? (records == 1 ? "record" : "records") : scored == nil ? nil : "strain", start: session.startedAt
            ))
        }
        for walk in treadmill where !walk.isActive && Day(walk.startedAt, calendar: calendar) == day {
            guard let end = walk.endedAt else { continue }
            let match = workouts.indices.first { !covered.contains($0) && overlapsMostly(walk.startedAt, end, workouts[$0]) }
            if let match { covered.insert(match) }
            let scored = match.flatMap { lines[$0].strain }
            var parts = ["\(LiftText.minutes(from: walk.startedAt, to: end)) min"]
            let metres = Treadmill.metres(walk)
            if metres > 0 { parts.append("\(units.distanceText(metres, digits: 1, locale: locale)) \(units.distanceName)") }
            if let calories = kcal(walk.id) { parts.append(calories) }
            let title = Treadmill.title(walk.mode())
            rows.append(TodayDone(
                name: title, label: title, sub: parts.joined(separator: " · "), value: scored.map { Format.number($0, digits: 1, locale: locale) },
                unit: scored == nil ? nil : "strain", start: walk.startedAt
            ))
        }
        for index in workouts.indices where !covered.contains(index) {
            let strain = lines[index].strain
            rows.append(TodayDone(
                name: Format.activity(workouts[index].activity), label: lines[index].label, sub: lines[index].sub,
                value: strain.map { Format.number($0, digits: 1, locale: locale) }, unit: strain == nil ? nil : "strain",
                start: workouts[index].start
            ))
        }
        return rows.sorted { $0.start < $1.start }
    }

    /// Whether a strength workout covers most of the shorter of the two.
    private static func isSame(_ session: LiftWorkout, _ workout: WorkoutRecord) -> Bool {
        guard strength.contains(workout.activity), let end = session.endedAt else { return false }
        return overlapsMostly(session.startedAt, end, workout)
    }

    /// Whether the workout and the span overlap for at least half of the shorter.
    static func overlapsMostly(_ start: Date, _ end: Date, _ workout: WorkoutRecord) -> Bool {
        let overlap = min(end, workout.end).timeIntervalSince(max(start, workout.start))
        let shorter = min(end.timeIntervalSince(start), workout.end.timeIntervalSince(workout.start))
        return overlap > 0 && overlap >= shorter / 2
    }
}
