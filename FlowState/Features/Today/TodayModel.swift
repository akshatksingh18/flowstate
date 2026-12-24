import Foundation

/// What the food diary holds for a day, read by the app layer and passed in.
struct FoodToday: Equatable {
    let eaten: Nutrients
    let entryCount: Int
    let goal: Nutrients?
    /// kcal burned so far, the labelled estimate; nil while it waits on its inputs.
    let maintenance: Double?
    /// The week's calorie bank as of today; nil without a goal.
    let bank: CalorieBank?
    var incompleteEnergy = false
    /// Marked as a Partial log, so nothing is counted down from it.
    var isPartial = false
    /// kcal, Apple's active plus basal energy so far, shown beside the estimate; nil unless both are known.
    var appleEnergy: Double?
    /// kcal, about where today ends if the evening stays quiet; nil for a past day.
    var byMidnight: Double?
    /// The logged sessions the calories counted, for their rows.
    var sessions: [Energy.Session] = []
    /// When the day's last food with caffeine was eaten; nil without one.
    var lastCaffeine: Date? = nil
    /// kcal a day the body goal plans under the burn (negative: over); nil without a cut or bulk rate.
    var plannedGap: Double? = nil

    var allowance: Double? { bank?.todayAllowance ?? goal?.energy }

    static let empty = FoodToday(eaten: Nutrients(), entryCount: 0, goal: nil, maintenance: nil, bank: nil)

    /// "+750 kcal banked this week"; nil without a bank.
    static func bankLine(_ food: FoodToday, units: Units = Units()) -> String? {
        food.bank.map { bank in
            bank.banked < 0 ? "\(units.energyText(-bank.banked)) \(units.energyName) over this week"
                : "\(units.signedEnergy(bank.banked)) \(units.energyName) banked this week"
        }
    }
}

/// Everything the Today page shows for a day, computed from the stored days without SwiftUI.
struct TodayModel: Equatable {
    struct LearningItem: Equatable {
        let label: String
        let sub: String
        let have: Int
        let need: Int
        let tone: Tone
    }

    struct WatchTile: Equatable {
        let label: String
        let sub: String
        let value: String
        let unit: String
        /// Oldest first, for the sparkline.
        let trend: [Double]
        let tone: Tone
    }

    let day: Day
    let isToday: Bool
    let sentence: TodaySentence
    let scores: [ScoreSummary]
    /// Each score's last 7 days and usual range, in the order of `scores`.
    let weeks: [ScoreWeek]
    /// Empty on a past day.
    let learning: [LearningItem]
    let watch: [WatchTile]
    /// Nil on a past day.
    let next: TodayNext?
    /// Whether what is next comes before food: until training is done or evening begins.
    let leadsWithNext: Bool
    let done: [TodayDone]
    let food: FoodToday
    let foodHeadline: FoodHeadline?
    /// The week's line; nil on a past day.
    let week: String?
    /// Last night's vitals outside your range, when there are enough to say so; empty otherwise and on a past day.
    var vitals: [Vitals.Reading] = []
    /// Tonight's bedtime, on today's evening until it passes; nil otherwise.
    var bedtime: Bedtime? = nil
    /// What Recovery suggests for training; today only, until evening.
    var plan: TodayPlan? = nil
    /// The week plan's lines for today (`WeekPlanLine`).
    var planned: [String] = []

    var asleep: TimeInterval?
    var sleepComparison: String?
    var steps: Double?
    var runDue = false
    var carriedLift = false
    var carriedRun = false
    var liftDue = true
    var hour = 0

    /// The daily overview stays useful when the Watch is still building a baseline.
    var hasScores: Bool { scores.contains(where: \.isReady) }

    var hasHistory: Bool { weeks.contains { $0.values.count >= 2 } }

    /// Rest days, a low morning and completed training don't lead with a prompt to start a lift.
    func prioritizesLift(resting: Bool) -> Bool {
        isToday && liftDue && leadsWithNext && next != nil && !resting && plan?.band != .red
    }

    func recoveryHeading(resting: Bool) -> String {
        if !isToday { return sentence.title }
        if resting { return "Rest mode is on" }
        if !done.isEmpty {
            return done.count == 1 ? "Workout complete" : "\(done.count) workouts complete"
        }
        if let score = scores.first(where: { $0.kind == .recovery }), case .band(let band) = score.tone {
            return ScoreSummary.bandTitle(band)
        }
        return "Your recovery"
    }

    struct Bedtime: Equatable {
        let plan: BedtimePlan
        /// "In bed by 22:40"
        let title: String
        /// "For 8h 10m asleep before your usual 06:50 wake: 8h target, 25m owed, 15m napped."
        let sub: String
        /// "Last caffeine 15:50, 6h 55m before bed · 290 mg today"; nil without caffeine logged.
        var caffeine: String? = nil
    }

    static func make(
        history inputs: [DailyInputs], profile: Profile, day: Day, now: Date, sleepTarget: TimeInterval,
        food: FoodToday, foodDays: Set<Day> = [], splits: [LiftSplit] = [], finished: [LiftWorkout] = [], isLifting: Bool = false,
        treadmill: [TreadmillSession] = [], weekPlan: WeekPlan = WeekPlan(),
        weekday: Int = 2, units: Units = Units(), calendar: Calendar = .current, locale: Locale = .current
    ) -> TodayModel {
        let history = ScoreHistory(inputs, calendar: calendar)
        let isToday = day == Day(now, calendar: calendar)
        let recovery = Recovery.compute(day, history: history)
        let strain = Strain.compute(day, history: history, profile: profile)
        let sleep = SleepScore.compute(day, history: history, profile: profile, target: sleepTarget)
        let stored = history[day]
        let next = isToday ? TodayNext.make(splits: splits, finished: finished, isLifting: isLifting, now: now, weekday: weekday,
                                            calendar: calendar, locale: locale) : nil
        let done = TodayDone.make(day: day, finished: finished, workouts: stored?.workouts ?? [], strain: strain.value,
                                  treadmill: treadmill, calories: food.sessions, units: units, calendar: calendar, locale: locale)
        let headline = FoodHeadline.make(food, isToday: isToday, units: units, locale: locale)

        var facts = TodaySentence.Facts()
        facts.recovery = recovery.value
        if case .waiting(let reason) = recovery { facts.waiting = reason }
        if let value = stored.flatMap(hrv) {
            facts.hrv = usual(history: history, day: day, logarithmic: true, calendar: calendar) { hrv($0) }?.place(value)
        }
        facts.asleep = stored?.sleep?.asleepSeconds
        facts.hasWatchData = stored?.hasData ?? false
        facts.next = next?.split.name
        facts.done = done.map(\.name)
        facts.strain = strain.value?.strain
        let hour = calendar.component(.hour, from: now)
        let strainWeek = ScoreWeek.make(.strain, day: day, partial: isToday, calendar: calendar) {
            Strain.compute($0, history: history, profile: profile).value?.strain
        }
        let plan = isToday && hour < TodaySentence.eveningHour ? recovery.value.map {
            TodayPlan.make(recovery: $0, hardDays: TodayPlan.hardDays(strainWeek, today: day, weekday: weekday, calendar: calendar),
                           usual: strainWeek.usual, strain: facts.strain, calendar: calendar, locale: locale)
        } : nil

        let tasks = WeekPlanLine.statuses(weekPlan, finished: finished, history: inputs, treadmill: treadmill,
                                          now: now, weekday: weekday, calendar: calendar)
        let due = tasks.first { $0.kind == .lift && !$0.doneToday }
        let run = tasks.first { $0.kind == .run && !$0.doneToday }
        return TodayModel(
            day: day,
            isToday: isToday,
            sentence: isToday ? TodaySentence.today(facts, hour: hour) : TodaySentence.past(facts),
            scores: [
                ScoreSummary.recovery(recovery),
                ScoreSummary.strain(strain),
                ScoreSummary.sleep(sleep, asleep: stored?.sleep?.asleepSeconds),
            ],
            weeks: [
                ScoreWeek.make(.recovery, day: day, calendar: calendar) { Recovery.compute($0, history: history).value?.score },
                strainWeek,
                ScoreWeek.make(.sleep, day: day, calendar: calendar) {
                    SleepScore.compute($0, history: history, profile: profile, target: sleepTarget).value?.score
                },
            ],
            learning: isToday ? learning(recovery: recovery, strain: strain, sleep: sleep, history: history, today: day) : [],
            watch: watch(history: history, day: day, isToday: isToday, units: units, calendar: calendar),
            next: next,
            leadsWithNext: hour < TodaySentence.eveningHour && done.isEmpty,
            done: done,
            food: food,
            foodHeadline: headline,
            week: isToday ? WeekLine.text(history: inputs, foodDays: foodDays, finishedLifts: finished, splitCount: splits.count,
                                          now: now, weekday: weekday, calendar: calendar) : nil,
            vitals: isToday ? vitalsNote(day, history: history) : [],
            bedtime: isToday ? bedtime(day, history: history, profile: profile, target: sleepTarget, now: now, food: food, calendar: calendar) : nil,
            plan: plan,
            planned: isToday ? WeekPlanLine.lines(weekPlan, finished: finished, splits: splits, history: inputs, treadmill: treadmill,
                                                  now: now, weekday: weekday, calendar: calendar) : [],
            asleep: facts.asleep,
            sleepComparison: DayFocus.comparison(asleep: facts.asleep, earlier: history.prior(7, before: day).compactMap { $0.sleep?.asleepSeconds }),
            steps: stored?.steps, runDue: run != nil, carriedLift: due?.carried == true,
            carriedRun: run?.carried == true, liftDue: weekPlan.liftDays.isEmpty || due != nil, hour: hour
        )
    }

    static func bedtime(
        _ day: Day, history: ScoreHistory, profile: Profile, target: TimeInterval, now: Date, food: FoodToday = .empty, calendar: Calendar
    ) -> Bedtime? {
        guard let plan = BedtimePlan.tonight(day, history: history, profile: profile, target: target),
              plan.isShown(at: now, calendar: calendar) else { return nil }
        return Bedtime(plan: plan, title: "In bed by \(Format.clock(plan.inBed, calendar: calendar))", sub: bedtimeWords(plan, calendar: calendar),
                       caffeine: food.lastCaffeine.map { caffeineWords(last: $0, total: food.eaten.caffeine ?? 0, inBed: plan.inBed, calendar: calendar) })
    }

    /// "Last caffeine 15:50, 6h 55m before bed · 290 mg today"; the amount and its unit keep one line.
    static func caffeineWords(last: Date, total: Double, inBed: Date, calendar: Calendar) -> String {
        let gap = inBed.timeIntervalSince(last)
        let when = gap > 0 ? ", \(Format.shortDuration(gap)) before bed" : ""
        return "Last caffeine \(Format.clock(last, calendar: calendar))\(when) · \(Format.number(total))\u{00A0}mg today"
    }

    /// Why that time: the need's parts, each left out when zero.
    static func bedtimeWords(_ plan: BedtimePlan, calendar: Calendar) -> String {
        var parts = ["\(Format.shortDuration(plan.need.target)) target"]
        if plan.need.debt / 4 >= 60 { parts.append("\(Format.shortDuration(plan.need.debt / 4)) owed") }
        if plan.need.naps >= 60 { parts.append("\(Format.shortDuration(plan.need.naps)) napped") }
        let range = plan.need.need != plan.need.target + plan.need.debt / 4 - plan.need.naps ? ", kept within your age's range" : ""
        return "For \(Format.shortDuration(plan.need.need)) asleep before your usual \(Format.clock(plan.wake, calendar: calendar)) wake: "
            + parts.joined(separator: ", ") + range + "."
    }

    /// The vitals outside your range last night, when at least `Vitals.todayCount` are.
    static func vitalsNote(_ day: Day, history: ScoreHistory) -> [Vitals.Reading] {
        let outside = Vitals.outside(Vitals.read(day, history: history))
        return outside.count >= Vitals.todayCount ? outside : []
    }

    /// "Sleeping heart rate and wrist temperature are outside your range."
    static func vitalsWords(_ readings: [Vitals.Reading]) -> String {
        let names = readings.map { $0.kind == .hrv ? "HRV" : $0.kind.rawValue.lowercased() }
        let list = names.count > 1 ? names.dropLast().joined(separator: ", ") + " and " + (names.last ?? "") : names.joined()
        return list.prefix(1).uppercased() + list.dropFirst() + " sat outside your range. Unusual for you, not a diagnosis; an easier day may help."
    }

    /// The scores still filling their history, with how far each has come.
    static func learning(
        recovery: ScoreOutcome<Recovery>, strain: ScoreOutcome<Strain>, sleep: ScoreOutcome<SleepScore>,
        history: ScoreHistory, today: Day
    ) -> [LearningItem] {
        var items: [LearningItem] = []
        if case .waiting(.calibrating(_, let have, let need)) = recovery {
            items.append(LearningItem(label: "Recovery", sub: "Wear your Watch to bed: about \(max(0, need - have)) more nights",
                                      have: have, need: need, tone: .recovery))
        }
        if case .waiting(.calibrating(let what, let have, let need)) = strain {
            items.append(LearningItem(label: "Strain", sub: "Needs \(need) \(Waiting.inSentence(what))", have: have, need: need, tone: .strain))
        }
        let earlier = sleep.value?.consistencyNightCount
            ?? history.prior(SleepScore.consistencyNights, before: today).compactMap(\.sleep).count
        if earlier < SleepScore.minimumConsistencyNights {
            items.append(LearningItem(
                label: "Regular bedtime",
                sub: "Needs \(SleepScore.minimumConsistencyNights) earlier nights; Sleep is out of 70 until then",
                have: earlier, need: SleepScore.minimumConsistencyNights, tone: .sleep
            ))
        }
        return items
    }

    /// ms, with enough heartbeat series to count.
    private static func hrv(_ day: DailyInputs) -> Double? {
        Recovery.Input.hrv.value(day).map { exp($0) }
    }

    private static func usual(
        history: ScoreHistory, day: Day, logarithmic: Bool = false, calendar: Calendar, _ value: (DailyInputs) -> Double?
    ) -> UsualRange? {
        let values = (1...UsualRange.days).reversed().compactMap { offset -> DayValue? in
            let earlier = day.adding(days: -offset, calendar: calendar)
            return history[earlier].flatMap(value).map { DayValue(day: earlier, value: $0) }
        }
        return UsualRange.make(values, before: day, logarithmic: logarithmic, calendar: calendar)
    }

    /// The Watch values of the day, each with its last 7 days and where you usually sit.
    static func watch(history: ScoreHistory, day: Day, isToday: Bool, units: Units, calendar: Calendar) -> [WatchTile] {
        let week = (0..<7).reversed().map { history[day.adding(days: -$0, calendar: calendar)] }
        let stored = history[day]
        var tiles: [WatchTile] = []

        func usualText(_ range: UsualRange?, else text: String) -> String {
            range.map { "Your usual \(Format.number($0.low))–\(Format.number($0.high))" } ?? text
        }

        if let minutes = stored?.wakingHeartRate, let last = minutes.last {
            let low = minutes.map(\.bpm).min() ?? last.bpm
            let high = max(minutes.map(\.bpm).max() ?? last.bpm, stored?.maxHeartRate ?? 0)
            let span = "\(Format.number(low))–\(Format.number(high))"
            let time = day.start(calendar: calendar).addingTimeInterval(Double(last.minute) * 60)
            let hourly = Dictionary(grouping: minutes) { $0.minute / 60 }
                .sorted { $0.key < $1.key }
                .compactMap { Statistics.mean($0.value.map(\.bpm)) }
            tiles.append(WatchTile(
                label: "Heart rate",
                sub: isToday ? "\(Format.clock(time, calendar: calendar)) · today \(span)" : "Awake, lowest to highest",
                value: isToday ? Format.number(last.bpm) : span, unit: "bpm", trend: hourly, tone: .heart
            ))
        }
        if let stored, let value = hrv(stored) {
            tiles.append(WatchTile(
                label: "HRV",
                sub: usualText(usual(history: history, day: day, logarithmic: true, calendar: calendar) { hrv($0) }, else: "While you slept"),
                value: Format.number(value), unit: "ms", trend: week.compactMap { $0.flatMap { hrv($0) } }, tone: .heart
            ))
        }
        if let sleeping = stored?.sleepingHeartRate {
            tiles.append(WatchTile(
                label: "Sleeping heart rate",
                sub: usualText(usual(history: history, day: day, calendar: calendar) { $0.sleepingHeartRate }, else: "While you slept"),
                value: Format.number(sleeping), unit: "bpm", trend: week.compactMap { $0?.sleepingHeartRate }, tone: .heart
            ))
        }
        if let steps = stored?.steps {
            let distance = stored?.walkingRunningDistance.map { "\(units.distanceText($0, digits: 1)) \(units.distanceName) walked and run" }
            let range = usual(history: history, day: day, calendar: calendar) { $0.steps }
            tiles.append(WatchTile(
                label: "Steps", sub: usualText(range, else: distance ?? (isToday ? "Today" : "That day")),
                value: Format.number(steps), unit: "", trend: week.compactMap { $0?.steps }, tone: .strain
            ))
        }
        return tiles
    }
}
