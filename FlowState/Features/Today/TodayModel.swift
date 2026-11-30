import Foundation

/// What the food diary holds for today, read by the app layer and passed in.
struct FoodToday: Equatable {
    let eaten: Nutrients
    let entryCount: Int
    let goal: Nutrients?
    /// kcal, the labelled maintenance estimate; nil while it waits on its inputs.
    let maintenance: Double?
    /// The week's calorie bank as of today; nil without a goal.
    let bank: CalorieBank?
    /// kcal, Apple's active plus basal energy so far, shown beside the estimate; nil unless both are known.
    var appleEnergy: Double?

    static let empty = FoodToday(eaten: Nutrients(), entryCount: 0, goal: nil, maintenance: nil, bank: nil)

    /// "This week: +750 saved · 1,609 left for today" over "14,491 of 16,100"; nil without a bank.
    static func bankLine(_ food: FoodToday, units: Units = Units()) -> (text: String, sub: String)? {
        guard let bank = food.bank else { return nil }
        let left = bank.todayAllowance - (food.eaten.energy ?? 0)
        let today = left >= 0 ? "\(units.energyText(left)) left for today" : "\(units.energyText(-left)) over for today"
        return ("This week: \(FoodModel.bankText(bank.banked, units: units)) · \(today)",
                "\(units.energyText(bank.eaten)) of \(units.energyText(bank.budget))")
    }
}

/// Everything the Today page shows, computed from the stored days without SwiftUI.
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
    let scores: [ScoreSummary]
    let learning: [LearningItem]
    let watch: [WatchTile]
    let workouts: [WorkoutLine]
    let food: FoodToday

    static func make(
        history inputs: [DailyInputs], profile: Profile, today: Day, sleepTarget: TimeInterval,
        food: FoodToday, units: Units = Units(), calendar: Calendar = .current
    ) -> TodayModel {
        let history = ScoreHistory(inputs, calendar: calendar)
        let recovery = Recovery.compute(today, history: history)
        let strain = Strain.compute(today, history: history, profile: profile)
        let sleep = SleepScore.compute(today, history: history, profile: profile, target: sleepTarget)
        let scores = [
            ScoreSummary.recovery(recovery),
            ScoreSummary.strain(strain),
            ScoreSummary.sleep(sleep, asleep: history[today]?.sleep?.asleepSeconds),
        ]
        return TodayModel(
            day: today,
            scores: scores,
            learning: learning(recovery: recovery, strain: strain, sleep: sleep, history: history, today: today),
            watch: watch(history: history, today: today, recovery: recovery.value, units: units, calendar: calendar),
            workouts: WorkoutLine.lines(history[today]?.workouts ?? [], strain: strain.value, units: units, calendar: calendar),
            food: food
        )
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

    /// The latest Watch values, each with its last 7 days.
    static func watch(history: ScoreHistory, today: Day, recovery: Recovery?, units: Units, calendar: Calendar) -> [WatchTile] {
        let week = (0..<7).reversed().map { history[today.adding(days: -$0, calendar: calendar)] }
        let day = history[today]
        var tiles: [WatchTile] = []

        if let minutes = day?.wakingHeartRate, let last = minutes.last {
            let time = today.start(calendar: calendar).addingTimeInterval(Double(last.minute) * 60)
            let low = minutes.map(\.bpm).min() ?? last.bpm
            let high = max(minutes.map(\.bpm).max() ?? last.bpm, day?.maxHeartRate ?? 0)
            let hourly = Dictionary(grouping: minutes) { $0.minute / 60 }
                .sorted { $0.key < $1.key }
                .compactMap { Statistics.mean($0.value.map(\.bpm)) }
            tiles.append(WatchTile(
                label: "Heart rate",
                sub: "\(Format.clock(time, calendar: calendar)) · today \(Format.number(low))–\(Format.number(high))",
                value: Format.number(last.bpm), unit: "bpm", trend: hourly, tone: .strain
            ))
        }
        let usual = { (input: Recovery.Input) in recovery?.contributions.first { $0.input == input }?.usual }
        if let rmssd = day?.overnightRMSSD, (day?.rmssdSeriesCount ?? 0) >= Recovery.minimumSeries {
            tiles.append(WatchTile(
                label: "HRV",
                sub: usual(.hrv).map { "Last night · usual \(Format.number($0)) ms" } ?? "Last night",
                value: Format.number(rmssd), unit: "ms",
                trend: week.compactMap { $0.flatMap { ($0.rmssdSeriesCount >= Recovery.minimumSeries) ? $0.overnightRMSSD : nil } },
                tone: .recovery
            ))
        }
        if let sleeping = day?.sleepingHeartRate {
            tiles.append(WatchTile(
                label: "Sleeping heart rate",
                sub: usual(.sleepingHeartRate).map { "Last night · usual \(Format.number($0))" } ?? "Last night",
                value: Format.number(sleeping), unit: "bpm",
                trend: week.compactMap { $0?.sleepingHeartRate }, tone: .recovery
            ))
        }
        if let steps = day?.steps {
            let distance = day?.walkingRunningDistance.map { "\(units.distanceText($0, digits: 1)) \(units.distanceName) walked and run" } ?? "Today"
            tiles.append(WatchTile(
                label: "Steps", sub: distance, value: Format.number(steps), unit: "",
                trend: week.compactMap { $0?.steps }, tone: .accent
            ))
        }
        return tiles
    }
}
