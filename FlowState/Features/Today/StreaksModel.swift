import Foundation

/// Today's streaks and goals, and its records and milestones, from the stored days, the days
/// with food logged and the lift log. Pure, so tests pin every rule.
struct StreaksModel: Equatable {
    struct Streak: Equatable {
        let label: String
        let sub: String
        let value: String
        let fraction: Double
    }

    struct Milestone: Equatable {
        let value: String
        let label: String
        let sub: String
        let fraction: Double
        /// A full accent ring; below it, grey progress towards it.
        var reached: Bool { fraction >= 1 }
    }

    let streaks: [Streak]
    let milestones: [Milestone]

    /// A bedtime counts when sleep began within this many minutes of the usual onset.
    static let bedtimeMinutes = 30.0
    /// The bedtime bar fills at a week of nights.
    static let bedtimeWeek = 7
    /// The month's run and walk workout distance goal, in metres.
    static let monthMetres = 100_000.0
    /// The nights-tracked steps; past the last, the ring stays full.
    static let nightSteps = [7, 14, 30, 60, 100, 182, 365]

    static func make(
        history inputs: [DailyInputs], foodDays: Set<Day>, finishedLifts: [LiftWorkout], splitCount: Int,
        today: Day, weekday: Int, rest: Set<Day> = [], units: Units = Units(), calendar: Calendar = .current, locale: Locale = .current
    ) -> StreaksModel {
        let past = inputs.filter { $0.day <= today }
        let history = ScoreHistory(past, calendar: calendar)
        let weekStart = today.weekStart(weekday: weekday, calendar: calendar)
        let food = run(foodDays, today: today, rest: rest, calendar: calendar)

        var streaks = [
            foodStreak(food),
            bedtimeStreak(past, history: history, today: today, rest: rest, calendar: calendar),
            liftStreak(finishedLifts, splitCount: splitCount, weekStart: weekStart, today: today, calendar: calendar),
        ]
        let milestones = [
            longestRun(past, units: units, calendar: calendar, locale: locale),
            liftRecord(finishedLifts, calendar: calendar, locale: locale),
            nightsTracked(past, calendar: calendar, locale: locale),
            monthDistance(past, today: today, units: units, locale: locale),
            greenWeek(history: history, weekStart: weekStart, today: today, calendar: calendar),
            monthRuns(past, today: today),
        ].compactMap { $0 }
        if rest.contains(today) {
            streaks = streaks.map { Streak(label: $0.label, sub: "\($0.sub) · paused for rest", value: $0.value, fraction: $0.fraction) }
        }
        return StreaksModel(streaks: streaks, milestones: milestones)
    }

    // MARK: Runs of days

    /// Missed days a run takes as rest in any 7 days, as the WHOOP app did: one or two are fine,
    /// a third ends the run.
    static let restDaysPerWeek = 2

    /// The current run of days, counted back from today when today is in the set and from
    /// yesterday otherwise (today isn't over), and the longest run up to today. A Rest mode day, or
    /// a missed day while no more than `restDaysPerWeek` fall in any 7, neither counts nor breaks a run.
    static func run(_ days: Set<Day>, today: Day, rest: Set<Day> = [], calendar: Calendar) -> (current: Int, best: Int) {
        var day = days.contains(today) || rest.contains(today) ? today : today.adding(days: -1, calendar: calendar)
        var current = 0
        var missed: [Day] = []
        while true {
            if days.contains(day) {
                current += 1
            } else if !rest.contains(day) {
                // Every missed day kept so far is later; the 7 days from this one hold the most of them.
                let weekOn = day.adding(days: 6, calendar: calendar)
                guard missed.filter({ $0 <= weekOn }).count < restDaysPerWeek else { break }
                missed.append(day)
            }
            day = day.adding(days: -1, calendar: calendar)
        }
        var best = current
        guard let first = days.union(rest).filter({ $0 <= today }).min() else { return (current, best) }
        var length = 0
        var gaps: [Day] = []
        day = first
        while day <= today {
            if days.contains(day) {
                length += 1
                best = max(best, length)
            } else if rest.contains(day) || day == today {
                // Rest mode, or today while it is open.
            } else if length > 0, gaps.filter({ $0 >= day.adding(days: -6, calendar: calendar) }).count < restDaysPerWeek {
                gaps.append(day)
            } else {
                length = 0
                gaps = []
            }
            day = day.adding(days: 1, calendar: calendar)
        }
        return (current, best)
    }

    // MARK: Streaks

    static func foodStreak(_ food: (current: Int, best: Int)) -> Streak {
        let sub = food.current == 0
            ? (food.best == 0 ? "Log food to start a streak" : "Log food today to start again · best \(food.best)")
            : "\(days(food.current)) in a row · best \(food.best)"
        return Streak(label: "Food logged", sub: sub, value: "\(food.current)",
                      fraction: food.best > 0 ? Double(food.current) / Double(food.best) : 0)
    }

    /// The nights whose sleep began within `bedtimeMinutes` of the median onset of the 13 nights
    /// before, the Sleep score's consistency rule; a night with under 5 earlier ones can't count.
    static func onTimeNights(_ inputs: [DailyInputs], history: ScoreHistory, calendar: Calendar) -> (nights: Set<Day>, judged: Int) {
        var nights: Set<Day> = []
        var judged = 0
        for day in inputs {
            guard let night = day.sleep else { continue }
            let onsets = history.prior(SleepScore.consistencyNights, before: day.day).compactMap(\.sleep)
                .map { SleepScore.onsetMinutes($0.start, calendar: calendar) }
            guard onsets.count >= SleepScore.minimumConsistencyNights, let usual = Statistics.median(onsets) else { continue }
            judged += 1
            if abs(SleepScore.onsetMinutes(night.start, calendar: calendar) - usual) <= bedtimeMinutes {
                nights.insert(day.day)
            }
        }
        return (nights, judged)
    }

    static func bedtimeStreak(_ inputs: [DailyInputs], history: ScoreHistory, today: Day, rest: Set<Day> = [], calendar: Calendar) -> Streak {
        let label = "Bedtime within \(Int(bedtimeMinutes)) min of usual"
        let onTime = onTimeNights(inputs, history: history, calendar: calendar)
        guard onTime.judged > 0 else {
            return Streak(label: label, sub: "Needs \(SleepScore.minimumConsistencyNights) earlier nights first", value: "—", fraction: 0)
        }
        let current = run(onTime.nights, today: today, rest: rest, calendar: calendar).current
        let sub = current == 1 ? "1 night in a row" : "\(current) nights in a row"
        return Streak(label: label, sub: sub, value: "\(current)", fraction: Double(current) / Double(bedtimeWeek))
    }

    static func liftStreak(_ finished: [LiftWorkout], splitCount: Int, weekStart: Day, today: Day, calendar: Calendar) -> Streak {
        let done = finished.filter {
            let day = Day($0.startedAt, calendar: calendar)
            return day >= weekStart && day <= today
        }.count
        guard splitCount > 0 else {
            return Streak(label: "Lift sessions this week", sub: "No split set · the plan comes from it", value: "\(done)", fraction: 0)
        }
        let plan = splitCount == 1 ? "Split: 1 workout" : "Split: \(splitCount) workouts"
        return Streak(label: "Lift sessions this week", sub: plan, value: "\(done)/\(splitCount)",
                      fraction: Double(done) / Double(splitCount))
    }

    // MARK: Milestones

    static func longestRun(_ inputs: [DailyInputs], units: Units = Units(), calendar: Calendar, locale: Locale) -> Milestone? {
        let runs: [(Day, Double)] = inputs.flatMap { day in
            day.workouts.filter(\.isRun).compactMap { run -> (Day, Double)? in run.distance.map { (day.day, $0) } }
        }
        guard let longest = runs.max(by: { $0.1 < $1.1 }), longest.1 > 0 else { return nil }
        return Milestone(value: units.distanceText(longest.1, digits: 1, locale: locale), label: "Longest run",
                         sub: "\(units.distanceName) · \(Format.shortDate(longest.0, calendar: calendar, locale: locale))", fraction: 1)
    }

    /// The newest finished session's first record (more reps at a load, or more load for the reps).
    static func liftRecord(_ finished: [LiftWorkout], calendar: Calendar, locale: Locale) -> Milestone? {
        for workout in finished.sorted(by: { $0.startedAt > $1.startedAt }) {
            guard let record = LiftProgress.records(in: workout, earlier: finished).first,
                  let exercise = workout.exercises.first(where: { $0.id == record.exerciseID }) else { continue }
            let date = Format.shortDate(Day(workout.startedAt, calendar: calendar), calendar: calendar, locale: locale)
            let set = record.set
            if set.load <= 0 {
                return Milestone(value: "\(set.reps)", label: exercise.name, sub: "\(LiftText.repsUnit(exercise.loadMode)) · \(date)", fraction: 1)
            }
            let load = Format.number(set.load, digits: set.load.rounded() == set.load ? 0 : 1, locale: locale)
            return Milestone(value: "\(load)×\(set.reps)\(exercise.loadMode == .timed ? "s" : "")", label: exercise.name, sub: "\(exercise.unit.rawValue) · \(date)", fraction: 1)
        }
        return nil
    }

    static func nightsTracked(_ inputs: [DailyInputs], calendar: Calendar, locale: Locale) -> Milestone? {
        let nights = inputs.filter { $0.sleep != nil }.map(\.day).sorted()
        guard let first = nights.first else { return nil }
        let count = nights.count
        let step = nightSteps.first { $0 >= count } ?? count
        let sub = count == step
            ? "since \(Format.shortDate(first, calendar: calendar, locale: locale))"
            : "next: \(step)"
        return Milestone(value: "\(count)", label: "Nights tracked", sub: sub, fraction: Double(count) / Double(step))
    }

    /// Run and walk workout distance this calendar month against `monthMetres`.
    static func monthDistance(_ inputs: [DailyInputs], today: Day, units: Units = Units(), locale: Locale) -> Milestone? {
        let moves: [(Day, WorkoutRecord)] = inputs.flatMap { day in
            day.workouts.filter { $0.isRun || $0.activity == WorkoutRecord.walking }.map { (day.day, $0) }
        }
        guard moves.contains(where: { ($0.1.distance ?? 0) > 0 }) else { return nil }
        let metres = moves.filter { $0.0.year == today.year && $0.0.month == today.month }.compactMap { $0.1.distance }.reduce(0, +)
        let goal = units.distanceText(monthMetres, digits: units.distance == .km ? 0 : 1, locale: locale)
        let done = Format.number((metres / units.distance.metres).rounded(.down), locale: locale)
        // The milestone keeps its name in miles; the progress reads in the chosen unit.
        return Milestone(value: done, label: "\(Format.number(monthMetres / 1_000, locale: locale)) km month",
                         sub: "\(done) of \(goal) \(units.distanceName)", fraction: metres / monthMetres)
    }

    /// This week's days with a green Recovery, out of the week's seven.
    static func greenWeek(history: ScoreHistory, weekStart: Day, today: Day, calendar: Calendar) -> Milestone? {
        var scored = 0
        var green = 0
        var day = weekStart
        while day <= today {
            if let recovery = Recovery.compute(day, history: history).value {
                scored += 1
                if recovery.band == .green { green += 1 }
            }
            day = day.adding(days: 1, calendar: calendar)
        }
        guard scored > 0 else { return nil }
        return Milestone(value: "\(green)/7", label: "Green week", sub: "days in the green", fraction: Double(green) / 7)
    }

    /// Runs this month against the best month's count.
    static func monthRuns(_ inputs: [DailyInputs], today: Day) -> Milestone? {
        let runs: [Day] = inputs.flatMap { day in day.workouts.filter(\.isRun).map { _ in day.day } }
        guard !runs.isEmpty else { return nil }
        let months = Dictionary(grouping: runs) { "\($0.year)-\($0.month)" }.mapValues(\.count)
        let current = months["\(today.year)-\(today.month)"] ?? 0
        let best = months.values.max() ?? current
        return Milestone(value: "\(current)", label: "Runs this month", sub: "best month \(best)",
                         fraction: best > 0 ? Double(current) / Double(best) : 0)
    }

    private static func days(_ count: Int) -> String { count == 1 ? "1 day" : "\(count) days" }
}
