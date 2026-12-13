import Foundation

/// Everything the Strain page shows for `day`.
struct StrainModel: Equatable {
    struct HeartRatePoint: Equatable {
        /// Minutes after midnight.
        let minute: Int
        let bpm: Double
    }

    struct WeekDay: Equatable {
        let day: Day
        let label: String
        let strain: Double?
        let isToday: Bool
    }

    /// This week's summed load so far against the mean of the same days in earlier weeks.
    struct WeekLoad: Equatable {
        let thisWeek: Double
        let usual: Double
        let weeks: Int
        var ratio: Double { usual > 0 ? thisWeek / usual : 0 }

        /// "12% harder than usual so far."; within 5% reads as usual.
        var sentence: String {
            let percent = Int(((ratio - 1) * 100).rounded())
            if abs(percent) < 5 { return "About as hard as usual so far." }
            return "\(abs(percent))% \(percent > 0 ? "harder" : "easier") than usual so far."
        }
    }

    /// One hour's steps, for the bar chart.
    struct HourSteps: Equatable {
        /// Hours from the day's start.
        let hour: Int
        /// "17:00".
        let label: String
        let steps: Double
    }

    static let chartStep = 5
    static let comparedWeeks = 4

    let day: Day
    let outcome: ScoreOutcome<Strain>
    let summary: ScoreSummary
    let headline: String
    let explanation: String
    /// 5-minute means of the waking heart rate.
    let heartRate: [HeartRatePoint]
    /// Each workout's minutes after midnight.
    let workoutSpans: [ClosedRange<Int>]
    /// bpm, the quiet waking level only minutes above add load.
    let quietHeartRate: Double?
    let workouts: [WorkoutLine]
    /// Empty on a day with no steps, or read before hours were.
    let hourlySteps: [HourSteps]
    let anchors: [Reading]
    let week: [WeekDay]
    /// Only for today: a past week has no "so far".
    let weekLoad: WeekLoad?

    /// The day against your usual day, then where the number comes from. Today is still adding up,
    /// so only a day already past your usual says so.
    static func words(_ strain: Double, measured: Int, inWorkouts: Int, usual: UsualRange?, isToday: Bool) -> (headline: String, explanation: String) {
        let minutes = "\(measured) minutes of heart rate, \(inWorkouts) in workouts."
        guard let usual else {
            return ("From \(measured) measured minutes, \(inWorkouts) in workouts",
                    "How hard your heart \(isToday ? "has worked today" : "worked"), from 0 to 21.")
        }
        let headline: String
        switch usual.place(strain) {
        case .above: headline = isToday ? "Already harder than your usual day" : "Harder than your usual day"
        case .inside: headline = isToday ? "In your usual day so far" : "A usual day for you"
        case .below: headline = isToday ? "Lighter than your usual day so far" : "Lighter than your usual day"
        }
        return (headline, "Your usual \(Format.number(usual.low, digits: 1))–\(Format.number(usual.high, digits: 1)). From \(minutes)")
    }

    static func make(
        history inputs: [DailyInputs], profile: Profile, day: Day, isToday: Bool = true, weekday: Int, calendar: Calendar = .current
    ) -> StrainModel {
        let history = ScoreHistory(inputs, calendar: calendar)
        let outcome = Strain.compute(day, history: history, profile: profile)
        let anchorOutcome = Strain.anchors(day, history: history, profile: profile)
        let quiet = anchorOutcome.value.map { Strain.quietIntensity(day, history: history, anchors: $0) }
        let minutes = history[day]?.wakingHeartRate ?? []
        let dayStart = day.start(calendar: calendar)
        let records = history[day]?.workouts ?? []

        let headline: String
        let explanation: String
        switch outcome {
        case .ready(let strain):
            let usual = ScoreWeek.make(.strain, day: day, partial: isToday, calendar: calendar) {
                Strain.compute($0, history: history, profile: profile).value?.strain
            }.usual
            let words = Self.words(strain.strain, measured: strain.measuredMinutes, inWorkouts: strain.workoutMinutes,
                                   usual: usual, isToday: isToday)
            headline = words.headline
            explanation = words.explanation
        case .waiting(.calibrating(let what, _, let need)):
            headline = "Strain starts after \(need) \(Waiting.inSentence(what))"
            explanation = what == "Days with your Watch"
                ? "FlowState first learns your usual heart rate while awake, from days with at least \(Strain.minimumMinutes) measured minutes."
                : "FlowState first learns your resting and highest heart rate."
        case .waiting(let reason):
            headline = isToday ? "No Strain for today" : "No Strain for this day"
            explanation = isToday ? reason.text + "." : "Your Watch has too little heart rate for it."
        }

        let quietBPM: Double? = {
            guard let anchors = anchorOutcome.value, let intensity = quiet?.value else { return nil }
            return anchors.restingHeartRate + intensity * (anchors.maximumHeartRate - anchors.restingHeartRate)
        }()

        return StrainModel(
            day: day,
            outcome: outcome,
            summary: ScoreSummary.strain(outcome),
            headline: headline,
            explanation: explanation,
            heartRate: chart(minutes),
            workoutSpans: records.map { record in
                let start = Int(record.start.timeIntervalSince(dayStart) / 60)
                let end = Int(record.end.timeIntervalSince(dayStart) / 60)
                return max(0, start)...max(max(0, start), min(1440, end))
            },
            quietHeartRate: quietBPM,
            workouts: WorkoutLine.lines(records, strain: outcome.value, calendar: calendar, detailed: true),
            hourlySteps: hours(history[day]?.hourlySteps, day: day, calendar: calendar),
            anchors: anchorRows(anchorOutcome, quiet: quiet, quietBPM: quietBPM, history: history, today: day, profile: profile),
            week: week(history: history, profile: profile, today: day, isToday: isToday, weekday: weekday, calendar: calendar),
            weekLoad: !isToday ? nil : weekLoad(history: history, profile: profile, today: day, weekday: weekday, calendar: calendar)
        )
    }

    /// Each hour's steps, labelled by its start; empty with no steps at all.
    static func hours(_ steps: [Double]?, day: Day, calendar: Calendar) -> [HourSteps] {
        guard let steps, steps.contains(where: { $0 > 0 }) else { return [] }
        let start = day.start(calendar: calendar)
        return steps.enumerated().map { hour, value in
            HourSteps(hour: hour, label: Format.clock(start.addingTimeInterval(Double(hour) * 3_600), calendar: calendar),
                      steps: value.rounded())
        }
    }

    /// "8,140 steps, the most (1,920) from 17:00."
    static func stepsSentence(_ hours: [HourSteps]) -> String? {
        guard let most = hours.max(by: { $0.steps < $1.steps }), most.steps > 0 else { return nil }
        let total = hours.reduce(0) { $0 + $1.steps }
        return "\(Format.number(total)) steps, the most (\(Format.number(most.steps))) from \(most.label)."
    }

    /// 5-minute means, so the chart stays light.
    static func chart(_ minutes: [HeartRateMinute]) -> [HeartRatePoint] {
        Dictionary(grouping: minutes) { $0.minute / chartStep }
            .sorted { $0.key < $1.key }
            .compactMap { key, values in
                Statistics.mean(values.map(\.bpm)).map { HeartRatePoint(minute: key * chartStep, bpm: $0) }
            }
    }

    static func anchorRows(
        _ outcome: ScoreOutcome<Strain.Anchors>, quiet: ScoreOutcome<Double>?, quietBPM: Double?,
        history: ScoreHistory, today: Day, profile: Profile
    ) -> [Reading] {
        let nights = history.prior(Strain.restingNights, before: today).compactMap(\.sleepingHeartRate).count
        let anchors: Strain.Anchors
        switch outcome {
        case .waiting(let reason):
            return [Reading(label: "Resting and maximum heart rate", sub: reason.text, value: "—", unit: "")]
        case .ready(let value):
            anchors = value
        }
        let formula = profile.age(on: today).map { 208 - 0.7 * Double($0) }
        let fromWorkout = formula.map { anchors.maximumHeartRate > $0 + 0.5 } ?? false
        var rows = [
            Reading(label: "Resting heart rate", sub: "Your middle sleeping heart rate over \(nights) nights",
                    value: Format.number(anchors.restingHeartRate), unit: "bpm"),
            Reading(label: "Maximum heart rate",
                    sub: fromWorkout
                        ? "Your highest in a workout, last 180 days"
                        : "Estimated from your age",
                    value: Format.number(anchors.maximumHeartRate), unit: "bpm"),
        ]
        switch quiet {
        case .ready:
            rows.append(Reading(label: "Awake but resting", sub: "Your usual over the last 30 days",
                                value: Format.number(quietBPM ?? 0), unit: "bpm"))
        case .waiting(let reason):
            rows.append(Reading(label: "Awake but resting", sub: reason.text, value: "—", unit: ""))
        case nil:
            break
        }
        return rows
    }

    /// Each day of the week that holds `today`, from `weekday` (1 Sunday ... 7 Saturday), scored up to it.
    static func week(
        history: ScoreHistory, profile: Profile, today: Day, isToday: Bool = true, weekday: Int, calendar: Calendar
    ) -> [WeekDay] {
        let start = today.weekStart(weekday: weekday, calendar: calendar)
        return (0..<7).map { offset in
            let day = start.adding(days: offset, calendar: calendar)
            let strain = day <= today ? Strain.compute(day, history: history, profile: profile).value?.strain : nil
            return WeekDay(day: day, label: isToday && day == today ? "Today" : Format.weekday(day, calendar: calendar),
                           strain: strain, isToday: isToday && day == today)
        }
    }

    /// The summed net load from the week's first day to `today`, against the same days of the
    /// four weeks before; nil until an earlier week has a scored day.
    static func weekLoad(history: ScoreHistory, profile: Profile, today: Day, weekday: Int, calendar: Calendar) -> WeekLoad? {
        let start = today.weekStart(weekday: weekday, calendar: calendar)
        let elapsed = max(0, calendar.dateComponents([.day], from: start.start(calendar: calendar), to: today.start(calendar: calendar)).day ?? 0)
        func load(weeksBack: Int) -> Double? {
            let loads = (0...elapsed).compactMap { offset in
                Strain.compute(start.adding(days: offset - 7 * weeksBack, calendar: calendar), history: history, profile: profile).value?.netLoad
            }
            return loads.isEmpty ? nil : loads.reduce(0, +)
        }
        guard let thisWeek = load(weeksBack: 0) else { return nil }
        let earlier = (1...comparedWeeks).compactMap { load(weeksBack: $0) }
        guard let usual = Statistics.mean(earlier), usual > 0 else { return nil }
        return WeekLoad(thisWeek: thisWeek, usual: usual, weeks: earlier.count)
    }
}
