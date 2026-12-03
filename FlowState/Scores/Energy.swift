import Foundation

/// The day's calories burned, Energy v2: every minute of the day counted once at one rate (asleep at
/// the resting rate, awake at 1.3 times it, a logged session or workout at its own), plus walking
/// and digestion, then matched to the calories learned from food and weight. An estimate, labelled
/// as one; it never moves the calorie goal. Rules and sources: scores.md.
struct Energy: Equatable {
    static let version = 2
    /// Awake minutes outside sessions, as a multiple of the resting rate.
    static let awakeFactor = 1.3
    /// kcal per kg per km walked above rest: ACSM's net walking cost.
    static let walkingCost = 0.5
    /// kcal per kg per metre run (0.005 × 0.2) and per metre climbed on a run (0.005 × 0.9), above rest.
    static let runningCost = 0.001
    static let climbingCost = 0.0045
    /// `HKWorkoutActivityType` walking: its minutes count as awake time and its distance as walking.
    static let walkingActivity: UInt = 52

    /// What the rates are built from.
    struct Person: Equatable {
        /// The seven-day mean weigh-in.
        let kilograms: Double
        /// Mifflin–St Jeor, kcal a day.
        let bmr: Double
        var perMinute: Double { bmr / 1_440 }
    }

    /// A stretch of the day with a rate of its own.
    struct Session: Equatable {
        enum Kind: Equatable {
            /// A treadmill or stair climber session logged in FlowState.
            case treadmill
            /// A lift session from the lift log.
            case lift
            /// An Apple running workout.
            case run
            /// Any other Apple workout, by `HKWorkoutActivityType`.
            case workout(UInt)
        }

        let kind: Kind
        /// The logged session's id; nil for an Apple workout.
        var id: UUID?
        /// The logged session's name: "Treadmill walk", "Pull".
        var title: String?
        let interval: DateInterval
        /// kcal over the whole interval, resting rate included.
        let kilocalories: Double
        /// A lift session's likely range, kcal.
        var low: Double?
        var high: Double?
        /// Metres it covers that Health also counts as walking or running distance.
        var metres: Double = 0
        /// kcal Apple counted for it, when it is an Apple workout.
        var appleEnergy: Double?

        /// The part of it from `start` to `until`, its calories in proportion.
        func clipped(from start: Date, to until: Date) -> Session? {
            let from = max(start, interval.start), to = min(until, interval.end)
            guard to > from else { return nil }
            let share = interval.duration > 0 ? to.timeIntervalSince(from) / interval.duration : 1
            return Session(kind: kind, id: id, title: title, interval: DateInterval(start: from, end: to), kilocalories: kilocalories * share,
                           low: low.map { $0 * share }, high: high.map { $0 * share }, metres: metres * share,
                           appleEnergy: appleEnergy)
        }
    }

    let person: Person
    /// Midnight starting the day.
    let start: Date
    /// Now, or the day's end for a finished day.
    let until: Date
    /// Midnight ending the day.
    let end: Date
    let asleepMinutes: Double
    /// True when a night came from the sleep target, not the Watch.
    let sleepAssumed: Bool
    /// Awake minutes outside sessions and workouts.
    let awakeMinutes: Double
    /// km walked outside runs and logged sessions; nil when Health had no distance.
    let walkingKilometres: Double?
    /// Logged sessions and Apple workouts, each its part up to `until`, oldest first.
    let sessions: [Session]
    let digestion: Double
    /// kcal a day added to match the calories learned from food and weight; nil until they exist.
    let offset: Double?
    /// kcal, Apple's active plus basal energy, shown beside, never added; nil unless both are known.
    let appleEnergy: Double?
    /// kcal still to come by midnight if the evening stays quiet; nil for a finished day.
    let restOfDay: Double?

    var asleep: Double { asleepMinutes * person.perMinute }
    var awake: Double { awakeMinutes * person.perMinute * Self.awakeFactor }
    var walking: Double { Self.walkingCost * person.kilograms * (walkingKilometres ?? 0) }
    var countedMinutes: Double { until.timeIntervalSince(start) / 60 }
    var isWholeDay: Bool { until >= end }
    /// The match's share so far, in proportion to the minutes counted.
    var match: Double? { offset.map { $0 * countedMinutes / 1_440 } }
    /// The day before the match: what the minutes alone add up to.
    var model: Double { asleep + awake + walking + sessions.map(\.kilocalories).reduce(0, +) + digestion }
    var total: Double { model + (match ?? 0) }
    /// About where the day ends; nil for a finished day.
    var byMidnight: Double? { restOfDay.map { total + $0 } }

    // MARK: Rates

    /// Mifflin–St Jeor.
    static func bmr(kilograms: Double, centimetres: Double, age: Int, sex: Profile.Sex) -> Double {
        10 * kilograms + 6.25 * centimetres - 5 * Double(age) + (sex == .male ? 5 : -161)
    }

    /// The person behind the rates, or what is missing for one.
    static func person(_ day: Day, kilograms: Double?, profile: Profile) -> ScoreOutcome<Person> {
        guard let kilograms else { return .waiting(.missing("a weigh-in in the last 7 days")) }
        guard let centimetres = profile.heightCentimeters else { return .waiting(.missing("height in Apple Health")) }
        guard let age = profile.age(on: day) else { return .waiting(.missing("date of birth in Apple Health")) }
        guard let sex = profile.sex else { return .waiting(.missing("biological sex in Apple Health")) }
        return .ready(Person(kilograms: kilograms, bmr: bmr(kilograms: kilograms, centimetres: centimetres, age: age, sex: sex)))
    }

    /// kcal a day to add so the model's mean over the learned window meets the learned calories.
    static func offset(learned: LearnedMaintenance?, models: [Double]) -> Double? {
        guard let learned, !models.isEmpty else { return nil }
        return learned.daily - models.reduce(0, +) / Double(models.count)
    }

    // MARK: Sleep

    /// A night of `target` length ending at 07:00 on `day`, for days without Watch sleep.
    static func assumedNight(endingOn day: Day, target: TimeInterval, calendar: Calendar = .current) -> DateInterval {
        let end = day.start(calendar: calendar).addingTimeInterval(7 * 3_600)
        return DateInterval(start: end.addingTimeInterval(-target), end: end)
    }

    /// The nights touching `day`: the one ending on it and, for a finished day, the next. A missing
    /// night is assumed from the target.
    static func nights(_ day: Day, ending: SleepNight?, next: SleepNight?, finished: Bool, target: TimeInterval,
                       calendar: Calendar = .current) -> (windows: [DateInterval], assumed: Bool) {
        var windows = [ending?.window ?? assumedNight(endingOn: day, target: target, calendar: calendar)]
        var assumed = ending == nil
        if finished {
            windows.append(next?.window ?? assumedNight(endingOn: day.adding(days: 1, calendar: calendar), target: target, calendar: calendar))
            assumed = assumed || next == nil
        }
        return (windows, assumed)
    }

    /// Tonight's usual bedtime: the median start of recent nights (one after midnight counts as
    /// late), or 07:00 tomorrow less the target.
    static func usualBedtime(_ day: Day, nights: [SleepNight], target: TimeInterval, calendar: Calendar = .current) -> Date {
        let minutes = nights.map { night -> Double in
            let parts = calendar.dateComponents([.hour, .minute], from: night.start)
            let minute = Double((parts.hour ?? 0) * 60 + (parts.minute ?? 0))
            return minute < 12 * 60 ? minute + 1_440 : minute
        }
        let start = day.start(calendar: calendar)
        guard let median = Statistics.median(minutes) else {
            return start.addingTimeInterval(1_440 * 60 + 7 * 3_600 - target)
        }
        return start.addingTimeInterval(median * 60)
    }

    // MARK: The day

    /// One day up to `now` (or the whole of it once it's over).
    /// - Parameters:
    ///   - sleep: the nights touching the day (`nights`); `sleepAssumed` when one came from the target.
    ///   - sessions: logged treadmill and lift sessions, with their whole calories.
    ///   - digestion: the day's food, `Nutrients.digestionEnergy` summed.
    ///   - bedtime: tonight's usual bedtime, for the rest of today.
    static func day(
        _ day: Day, now: Date, person: Person, inputs: DailyInputs?, sleep: [DateInterval], sleepAssumed: Bool,
        sessions logged: [Session], digestion: Double, offset: Double?, bedtime: Date, calendar: Calendar = .current
    ) -> Energy {
        let start = day.start(calendar: calendar)
        let end = day.adding(days: 1, calendar: calendar).start(calendar: calendar)
        let until = min(max(now, start), end)
        let rate = person.perMinute

        // Apple workouts, less the minutes a logged session already covers. Walks stay awake time.
        let loggedIntervals = logged.map(\.interval)
        var apple: [Session] = []
        for workout in inputs?.workouts ?? [] where workout.activity != walkingActivity && workout.end > workout.start {
            let interval = DateInterval(start: workout.start, end: workout.end)
            let covered = Self.minutes(overlapping: interval, loggedIntervals)
            let minutes = interval.duration / 60
            let share = max(0, minutes - covered) / minutes
            guard share > 0 else { continue }
            let session: Session
            if workout.isRun {
                let metres = workout.distance ?? 0
                let above = person.kilograms * (runningCost * metres + climbingCost * (workout.elevationGain ?? 0))
                session = Session(kind: .run, interval: interval, kilocalories: (minutes * rate + above) * share,
                                  metres: metres * share, appleEnergy: workout.activeEnergy)
            } else {
                let above = workout.activeEnergy ?? minutes * rate * (awakeFactor - 1)
                session = Session(kind: .workout(workout.activity), interval: interval, kilocalories: (minutes * rate + above) * share,
                                  appleEnergy: workout.activeEnergy)
            }
            apple.append(session)
        }

        let counted = (logged + apple).compactMap { $0.clipped(from: start, to: until) }.sorted { $0.interval.start < $1.interval.start }
        let busy = union(counted.map(\.interval))
        let asleep = union(sleep.compactMap { clip($0, start, until) })
        let asleepMinutes = max(0, asleep.map(\.duration).reduce(0, +) / 60 - minutes(overlapping: asleep, busy))
        let busyMinutes = busy.map(\.duration).reduce(0, +) / 60
        let countedMinutes = until.timeIntervalSince(start) / 60

        // Health's distance counts a run's and a treadmill's metres too.
        let walkingKilometres = inputs?.walkingRunningDistance.map { distance in
            max(0, distance - counted.map(\.metres).reduce(0, +)) / 1_000
        }
        var apples: Double?
        if let active = inputs?.activeEnergy, let basal = inputs?.basalEnergy { apples = active + basal }

        var restOfDay: Double?
        if until < end {
            let remaining = end.timeIntervalSince(until) / 60
            let asleepLater = end.timeIntervalSince(min(end, max(until, bedtime))) / 60
            restOfDay = (remaining - asleepLater) * rate * awakeFactor + asleepLater * rate + (offset ?? 0) * remaining / 1_440
        }
        return Energy(
            person: person, start: start, until: until, end: end, asleepMinutes: asleepMinutes, sleepAssumed: sleepAssumed,
            awakeMinutes: max(0, countedMinutes - asleepMinutes - busyMinutes), walkingKilometres: walkingKilometres,
            sessions: counted, digestion: digestion, offset: offset, appleEnergy: apples, restOfDay: restOfDay
        )
    }

    // MARK: Intervals

    private static func clip(_ interval: DateInterval, _ start: Date, _ end: Date) -> DateInterval? {
        let from = max(start, interval.start), to = min(end, interval.end)
        return to > from ? DateInterval(start: from, end: to) : nil
    }

    /// Overlapping intervals merged, oldest first.
    static func union(_ intervals: [DateInterval]) -> [DateInterval] {
        var merged: [DateInterval] = []
        for interval in intervals.sorted(by: { $0.start < $1.start }) {
            if let last = merged.last, interval.start <= last.end {
                merged[merged.count - 1] = DateInterval(start: last.start, end: max(last.end, interval.end))
            } else {
                merged.append(interval)
            }
        }
        return merged
    }

    /// Minutes of `interval` inside any of `others`.
    static func minutes(overlapping interval: DateInterval, _ others: [DateInterval]) -> Double {
        union(others).compactMap { clip($0, interval.start, interval.end) }.map(\.duration).reduce(0, +) / 60
    }

    /// Minutes where the two sets of intervals overlap.
    static func minutes(overlapping first: [DateInterval], _ second: [DateInterval]) -> Double {
        union(first).map { minutes(overlapping: $0, second) }.reduce(0, +)
    }
}
