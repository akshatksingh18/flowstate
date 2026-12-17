import Foundation

/// What one page's explanation says, opened from the line at the page's end. The numbers come from
/// the rules themselves, so a changed rule changes its explanation.
struct HowItWorks: Equatable {
    struct Row: Equatable {
        let label: String
        let value: String
    }

    struct Part: Equatable {
        let title: String
        let text: String
        var rows: [Row] = []
    }

    let title: String
    let parts: [Part]
}

extension HowItWorks {
    static func recovery(locale: Locale = .current) -> HowItWorks {
        let low = Format.number(Recovery.score(z: -Recovery.bandZ), locale: locale)
        let high = Format.number(Recovery.score(z: Recovery.bandZ), locale: locale)
        let weights = Recovery.Input.allCases.map { (input: Recovery.Input) -> Row in
            Row(label: RecoveryModel.name(input), value: weight(input, locale: locale))
        }
        return HowItWorks(title: "How Recovery works", parts: [
            Part(title: "Compared with you", text: "Last night against your own last \(Recovery.baselineNights) nights, never against other people. A usual night scores 50. It starts after \(Recovery.minimumNights) nights with your Watch."),
            Part(title: "What counts", text: "The percentage is how much each one counts. When one is missing, the others share its part.", rows: weights),
            Part(title: "What moved it", text: "Green bars raised the score, red ones lowered it. Longer means it mattered more."),
            Part(title: "High, Medium, Low", text: "Above \(high) is High and below \(low) is Low. Between them is Medium, a usual night. Today's shaded band is different: where your own scores sat over the last 60 days."),
            Part(title: "HRV", text: "Heart-rate variability is the small change in time from one heartbeat to the next. It tends to drop when you are tired or unwell."),
            Part(title: "Vitals", text: "Each of last night's vitals against your range: the middle of your last \(Vitals.nights) nights, wide enough to hold about 19 nights in 20, from \(Vitals.minimumNights) nights. Today mentions it when \(Vitals.todayCount) or more are outside. Outside means unusual for you, never ill. Blood oxygen is read to ±4%, so it shows but never counts."),
            Part(title: "Heart alerts", text: "When Apple Watch sends a high, low or irregular rhythm notification, a line under the score says so, on the day it came. It is read from Apple Health and never counts."),
        ])
    }

    private static func weight(_ input: Recovery.Input, locale: Locale) -> String {
        let percent = "\(Format.number(input.weight * 100, locale: locale))%"
        switch input {
        case .sleep: return "\(percent), adds at most one step"
        case .respiratoryRate, .wristTemperature: return "\(percent), only if it rises"
        case .hrv, .sleepingHeartRate: return percent
        }
    }

    static let strain = HowItWorks(title: "How Strain works", parts: [
        Part(title: "What adds strain", text: "Every measured minute your heart beats faster than when you're awake but resting. Harder minutes add much more, and time below that level adds nothing."),
        Part(title: "From 0 to 21", text: "The scale gets harder to climb as the day's strain grows, so workouts don't simply add up. It is FlowState's own number and won't match another app's."),
        Part(title: "Your heart-rate levels", text: "Resting is your middle sleeping heart rate over the last \(Strain.restingNights) nights. Maximum is estimated from your age, or your highest in a workout over the last \(Strain.maximumHeartRateDays) days if that is higher. Awake but resting is your usual over the last \(Strain.quietDays) days."),
        Part(title: "Against your usual day", text: "The headline sets the day against your usual: the middle of the \(UsualRange.days) days before, one spread either side, about two days in three. Today says \"so far\" until it ends."),
        Part(title: "Against your usual week", text: "This week so far against the same days of up to \(StrainModel.comparedWeeks) earlier weeks."),
    ])

    static func sleep(range: ClosedRange<Double>, locale: Locale = .current) -> HowItWorks {
        let hours = "\(Format.number(range.lowerBound, locale: locale))–\(Format.number(range.upperBound, locale: locale)) hours"
        return HowItWorks(title: "How Sleep works", parts: [
            Part(title: "What counts", text: "Three parts add up to 100.", rows: [
                Row(label: "Time asleep", value: "50"), Row(label: "Regular bedtime", value: "30"), Row(label: "Interruptions", value: "20"),
            ]),
            Part(title: "Time asleep", text: "Full points for all the sleep you needed, and its share for less."),
            Part(title: "Regular bedtime", text: "Full points within \(Format.number(SleepModel.fullPointsWindow, locale: locale)) minutes of your usual bedtime over the last \(SleepScore.consistencyNights) nights, none from 2½ hours away. It joins the score after \(SleepScore.minimumConsistencyNights) nights."),
            Part(title: "Interruptions", text: "Full points up to 10 minutes awake after falling asleep, none from 70."),
            Part(title: "Sleep you need", text: "Your target, plus a quarter of what you missed over the last \(SleepScore.debtNights) nights, minus naps, kept within the \(hours) that suit your age."),
            Part(title: "Where it comes from", text: "A bar for each of those \(SleepScore.debtNights) nights: your sleep against your target. Only the short nights add to what's owed; a long night doesn't pay them back, and each night drops out after \(SleepScore.debtNights)."),
            Part(title: "Morning note", text: "Off unless you turn it on in Settings. Once the night reaches the phone, before noon, one notification says so when \(Vitals.todayCount) or more vitals sat outside your range or you slept an hour or more short of your need. Silent on ordinary nights; made on the phone."),
            Part(title: "Stages", text: "Your Watch estimates them from your wrist, so they don't change the score."),
            Part(title: "Regularity", text: "How often you're asleep or awake at the same clock time on days in a row, over \(SleepRegularity.nights) nights: 100 is the same every day. Naps count as awake. It isn't part of the score; steadier sleepers lived longer in a large study."),
            Part(title: "Daylight", text: "Time in daylight the day before, from your Watch's light sensor, beside your usual. Context only."),
            Part(title: "Heart rate overnight", text: "The Watch's heart rate from falling asleep to waking, as five-minute medians, with its lowest point. The band is your usual sleeping heart rate over \(UsualRange.days) nights."),
            Part(title: "Tonight", text: "From \(BedtimePlan.fromHour):00, Today gives a time to be in bed: tomorrow's need before your usual wake time over \(BedtimePlan.nights) nights, plus your usual time awake in the night."),
            Part(title: "Breathing disturbances", text: "Apple's count of brief pauses or shallow breaths an hour of sleep, beside your usual over \(UsualRange.days) nights once \(UsualRange.minimumCount) are in. Context, not a diagnosis; Apple's own sleep apnoea alert is the one to act on."),
        ])
    }

    static func food(spread: CalorieBank.Spread, locale: Locale = .current) -> HowItWorks {
        let saved = spread == .even ? "shared over the days left" : "all of it ready to use today"
        return HowItWorks(title: "How Food works", parts: [
            Part(title: "Calorie bank", text: "Eat under your goal and the rest is banked for later in the week, \(saved); on any day, All today on the card puts the whole bank into today. Your daily goal stays the same, and days with nothing logged don't count. Going over never asks you to eat below what your body burns at rest, or below a goal that's already under it."),
            Part(title: "Calories you burn", text: "Every minute counts once: asleep at your resting rate (from your weight, height, age and sex), awake at \(Format.number(Energy.awakeFactor, digits: 1, locale: locale)) times it, plus walking from Health's distance, treadmill sessions from their speed and incline, lift sessions from your log, other workouts with Apple's calories, and digesting food (a quarter of protein's calories, less for carbs and fat). By midnight assumes a quiet evening. It never changes your goal."),
            Part(title: "Learned from your weight", text: "What you ate on average, plus or minus what your weight trend gained or lost, over the last \(LearnedMaintenance.windowDays) days, in your log's own calories. It shows after \(LearnedMaintenance.minimumDays) days with most of them logged; the likely range holds about four times in five. The day is matched to it: the gap between it and the minutes' average is added across the day, covering your own resting rate, how much you move sitting and standing, and food you didn't log."),
            Part(title: "Weekly check-in", text: "Once a week it puts the calories you burn next to your body goal's rate and suggests a food goal, at most \(Format.number(GoalCheckIn.largestStep)) kcal away and never under \(Format.number(GoalCheckIn.lowest)). Your goal changes only when you tap Use."),
            Part(title: "Lifting", text: "From the share of sets for big muscles (legs, glutes and back) as a multiple of your resting rate, with an afterburn; a gap of over 5 minutes counts as awake time. No method measures lifting well, so it shows as a range of \(Format.number(LiftEnergy.spread * 100, locale: locale))% either way, and heart rate stays out."),
            Part(title: "Apple's number", text: "From the Watch's heart rate and motion. In studies its calorie error ran from about 10% for running to over 100% for walking, and it can't see a treadmill's incline, so it's shown beside, not added."),
            Part(title: "Typed meals", text: "Only your own foods and saved meals are used, and nothing leaves your phone. An amount you leave out is last time's, or one serving. A food you pick for a word is remembered."),
            Part(title: "Recipes", text: "The ingredients' numbers, divided by the cooked weight or the portions. Water lost in cooking is counted only if you weigh the pot. If one ingredient has no value for a nutrient, the dish has none either."),
            Part(title: "Protein left for dinner", text: "Saved meals that get you close to your protein goal and fit the calories left. It shows until you log dinner."),
            Part(title: "Water", text: "Each button saves a glass to Apple Health as water, and water other apps logged there is added. There is no daily target: what people need varies with size, activity and heat, and food brings water too."),
            Part(title: "Protein by meal", text: "Each meal's protein against \(Format.number(ProteinMeals.gramsPerKilogram, digits: 1, locale: locale)) g per kg of your weight, the amount a review suggests makes the most of a meal when spread over about 4. The day's total matters more."),
        ])
    }

    static func body(units: Units) -> HowItWorks {
        HowItWorks(title: "How Body works", parts: [
            Part(title: "Your weight", text: "Each dot is a day's first weigh-in. The line is your 7-day average, so one odd day doesn't move it much."),
            Part(title: "Where you're heading", text: "Your last 4 weeks, from weigh-ins on at least four days across two weeks. The date carries that on in a straight line, so it is an estimate. It is left out while your weight is steady or moving away from your goal."),
            Part(title: "Goal weight", text: "The one you typed under Goal, else where your weekly rate leads by its end date."),
            Part(title: "Food log and scale", text: "What you ate against what you burned, at roughly \(units.energyPerKilogram), over days of the last 4 weeks with food logged. If the two don't match, some food may not be logged or the estimate may be off. Your food goal stays the same."),
        ])
    }

    /// What the waist-to-height line means, with its own numbers.
    static func waistToHeight(_ ratio: BodyModel.Ratio) -> HowItWorks {
        let guide = Format.number(WaistToHeight.guide, digits: 1)
        return HowItWorks(title: "Waist to height", parts: [
            Part(title: "Yours: \(ratio.value)", text: "\(ratio.say) \(ratio.inputs)."),
            Part(title: "What it shows", text: "Under half your height (\(guide)) is the common guide. It follows belly fat, which BMI misses. It updates each time you measure your waist at the navel."),
        ])
    }

    static var cutCheck: HowItWorks {
        let limit = Format.number(CutCheck.weeklyPercent, digits: 1), protein = Format.number(CutCheck.proteinPerKilogram, digits: 1)
        return HowItWorks(title: "How this check works", parts: [
            Part(title: "How fast you lose", text: "Your 4-week trend against your weight. It speaks up above \(limit)% a week. In a study of athletes on a cut, 0.7% a week gained lean mass and 1.4% did not. The groups were small, so your goal is yours to set."),
            Part(title: "Protein and fibre", text: "It also speaks up when protein averages under \(protein) g per kg of your weight, or fibre under \(Format.number(CutCheck.fibre)) g, over your last \(CutCheck.loggedDays) logged days. Days with a value missing, or that look half logged, are left out."),
            Part(title: "When it shows", text: "Only during a cut, from its third week, one line at a time. Nothing here changes your goals."),
        ])
    }

    static func workouts(units: Units) -> HowItWorks {
        HowItWorks(title: "How Workouts works", parts: [
            Part(title: "The last 7 days", text: "Your usual is an average week of the \(RecentWorkouts.usualWeeks) before, by time. Within 20% of it reads as usual."),
            Part(title: "Strain", text: "What the workout would be on its own, so a day's workouts don't simply add up to its Strain."),
            Part(title: "Personal bests", text: "From the last \(ScoreHistory.span) days of Apple Health. The 5 km is the fastest stretch inside any run."),
            Part(title: "Pace at the same heart rate", text: "Each run's pace, scaled to your usual running heart rate and averaged by week. It is an estimate. Faster per \(units.distanceName) at the same heart rate means fitter."),
            Part(title: "This week", text: "Apple's exercise minutes, each a minute of brisk walking or harder, against WHO's \(Format.number(ActivityWeek.target)) a week, and days with a lift session or strength workout against \(ActivityWeek.strengthTarget)."),
            Part(title: "Next run", text: "Your longest run of the last \(RunJump.days) days plus 10%. Runs that jumped further than that came with more injuries in a study of 5,205 runners."),
            Part(title: "Easy and hard", text: "The Watch's heart rate in each run over \(RunIntensity.weekCount) weeks, split at the top of zone 2 (70% of your heart-rate reserve). Most endurance athletes run about 80% easy; one trial in recreational runners favoured it, too small to be sure."),
            Part(title: "This week's load", text: "The average day's Strain over each 7 days, the last ending yesterday, against the \(StrainWeeks.compared) spans before it. A span needs \(StrainWeeks.minimumDays) scored days. It is context: a week against the month before doesn't predict injury reliably."),
        ])
    }

    static func fitness(locale: Locale = .current) -> HowItWorks {
        HowItWorks(title: "How Fitness works", parts: [
            Part(title: "Cardio fitness", text: "Apple's VO2 max estimate, from outdoor walks, runs and hikes. Its level can read about 6 low for any one person, so the page shows how it moves over \(Fitness.trendDays) days: the straight line through the readings. Under \(Format.number(Fitness.steadyVO2, digits: 1, locale: locale)) either way reads as steady. Higher fitness goes with longer life in large studies."),
            Part(title: "Heart-rate recovery", text: "How far your heart rate falls in the minute after a workout, measured by the Watch. Faster is fitter. \(Format.number(Fitness.slowRecovery, locale: locale)) bpm or less is the slow band studies link with higher risk; one slow reading after an easy workout means little."),
            Part(title: "For your age", text: "Cardio fitness is shaded with the middle half of measured treadmill tests for your sex and age decade, from 7,783 US tests (FRIEND registry). Apple's estimate can read about 6 low, so it is a range, not a rank."),
            Part(title: "Walking heart rate", text: "Apple's average heart rate while you walk, one a day. Lower at the same pace usually reads fitter; heat, illness and a brisker walk raise it. Under \(Format.number(Fitness.steadyWalking, locale: locale)) bpm either way over \(Fitness.trendDays) days reads as steady."),
            Part(title: "Not a test", text: "All three come from the Watch during everyday life, not a lab. Read the trend, not a single number."),
        ])
    }

    /// `ranges` is each zone's heart rate, easiest first.
    static func workout(zones ranges: [String], anchors: Strain.Anchors?, locale: Locale = .current) -> HowItWorks? {
        guard let anchors, ranges.count == WorkoutDetailModel.zoneNames.count else { return nil }
        let rest = Format.number(anchors.restingHeartRate, locale: locale), most = Format.number(anchors.maximumHeartRate, locale: locale)
        let rows = zip(WorkoutDetailModel.zoneNames, ranges).map { (name: String, range: String) -> Row in Row(label: name, value: range) }
        return HowItWorks(title: "How zones work", parts: [
            Part(title: "Heart-rate zones", text: "How hard your heart worked, set by your resting (\(rest)) and maximum (\(most)) heart rate, in beats per minute.", rows: rows),
            Part(title: "Where they come from", text: "Resting is your usual while asleep. Maximum is estimated from your age, or your highest in a workout over the last \(Strain.maximumHeartRateDays) days if that is higher."),
            Part(title: "Over the run", text: "Pace is read over each \(Format.number(RunTrace.window, locale: locale)) seconds, so a short stop doesn't spike it; slower than 20 minutes per km counts as stopped. The route's colours run from your own fastest stretch, green, to your slowest, orange."),
            Part(title: "How hard it was", text: "Effort is Apple's 1 to 10: yours if you rated it on the Watch, its estimate otherwise. Strain is what your heart did; they can differ."),
            Part(title: "Recovery after", text: "How far your heart rate fell in the minute after this workout, the Watch's own reading. \(Format.number(Fitness.slowRecovery, locale: locale)) bpm or less is the slow band."),
        ])
    }

    static let trends = HowItWorks(title: "How Trends works", parts: [
        Part(title: "Your usual", text: "The middle of the \(UsualRange.days) days before, and the range about two days in three fall in. It appears after \(UsualRange.minimumCount) days."),
        Part(title: "Missing days", text: "A day with nothing recorded is a gap, never zero."),
        Part(title: "Today", text: "Steps, Strain, calories and protein build through the day, so they end yesterday. The rest include today."),
        Part(title: "The month", text: "Each day's Recovery in its band colour, or Sleep and Strain shaded by how high they were. Today's Strain waits until the day ends."),
        Part(title: "The year", text: "Recovery averaged by month, once a month has \(YearReview.minimumDays) scored days, with the year's running, lifting, sleep and weight change. This year counts to yesterday."),
    ])
}
