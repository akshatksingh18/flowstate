import Foundation

/// Everything the Sleep page shows for the main sleep that ended on `day`, and tonight's need.
struct SleepModel: Equatable {
    struct Part: Equatable {
        let label: String
        let sub: String
        /// Nil while the part is not scored yet.
        let points: Double?
        let maximum: Double
    }

    struct Stage: Equatable {
        let name: String
        let seconds: Double
        let isAwake: Bool
    }

    /// One night's main sleep on the page's sleep-times chart.
    struct Bedtime: Equatable {
        let day: Day
        /// Minutes after noon the sleep began.
        let onset: Double
        /// Minutes after noon it ended: the onset plus its length, so past midnight stays above it.
        let wake: Double
        let isLast: Bool
    }

    /// One of the nights behind tonight's sleep debt: what you slept against your target.
    struct OwedNight: Equatable {
        let day: Day
        let asleep: TimeInterval
        /// Asleep minus the target: below zero adds to the debt; above it adds nothing.
        let difference: TimeInterval
    }

    static let bedtimeNights = 14
    static let breathingSparkNights = 30
    /// Minutes either side of the usual bedtime that still score full consistency points.
    static let fullPointsWindow = 15.0

    let day: Day
    let outcome: ScoreOutcome<SleepScore>
    let summary: ScoreSummary
    let headline: String
    let explanation: String
    let parts: [Part]
    let stages: [Stage]
    /// The stages through the night; nil when the stored night has totals only.
    let timeline: SleepTimeline?
    /// The need for the night that ends the next day; tonight's when the day is today.
    let need: SleepScore.Need
    let needRange: ClosedRange<Double>
    let bedtimes: [Bedtime]
    /// Minutes after noon, the median of the earlier nights; nil until there are enough.
    let usualBedtime: Double?
    /// "Weekends: the middle of your sleep 1h 10m later than weeknights, over 4 weeks.", with the
    /// waist finding from an hour later.
    static func weekendWords(_ minutes: Double) -> String {
        let lead = "Weekends: the middle of your sleep "
        let tail = " weeknights, over 4 weeks."
        guard abs(minutes) >= WeekendShift.same else { return lead + "within \(Int(WeekendShift.same)) min of" + tail }
        let shift = Format.shortDuration(abs(minutes) * 60)
        let line = lead + shift + (minutes > 0 ? " later than" : " earlier than") + tail
        guard minutes >= WeekendShift.large else { return line }
        return line + " An hour or more went with a slightly larger waist in a review of 27 studies, which observed rather than tested."
    }

    /// The Sleep Regularity Index over the 14 nights ending `day`; nil until 7 pairs of nights.
    let regularity: Double?
    /// Where the index usually sits, from the 60 days before `day`.
    let regularityUsual: UsualRange?
    /// How much later the middle of weekend nights sits than weeknights', in minutes; nil until
    /// there are enough of both.
    var weekendShift: Double? = nil
    /// Minutes in daylight the day before the night, and their usual range; nil without a reading.
    var daylight: Double? = nil
    var daylightUsual: UsualRange? = nil
    /// The night's breathing disturbances an hour, their usual range and the last 30 nights'
    /// values for a sparkline; nil without a reading.
    var breathing: Double? = nil
    var breathingUsual: UsualRange? = nil
    var breathingNights: [Double] = []
    /// The main sleep, for reading its heart rate; and your usual sleeping heart rate before it.
    var night: DateInterval? = nil
    var sleepingHeartUsual: UsualRange? = nil
    /// The nights tonight's debt is counted over, oldest first; nights without sleep are left out.
    var owedNights: [OwedNight] = []

    static func make(
        history inputs: [DailyInputs], profile: Profile, day: Day, isToday: Bool = true, target: TimeInterval,
        calendar: Calendar = .current
    ) -> SleepModel {
        let history = ScoreHistory(inputs, calendar: calendar)
        let outcome = SleepScore.compute(day, history: history, profile: profile, target: target)
        let night = history[day]?.sleep
        let tomorrow = day.adding(days: 1, calendar: calendar)
        let prior = history.prior(SleepScore.consistencyNights, before: day).compactMap(\.sleep)
            .map { SleepScore.onsetMinutes($0.start, calendar: calendar) }
        let usual = prior.count >= SleepScore.minimumConsistencyNights ? Statistics.median(prior) : nil

        let headline: String
        let explanation: String
        var parts: [Part] = []
        switch outcome {
        case .ready(let sleep):
            let start = night.map { Format.clock($0.start, calendar: calendar) } ?? ""
            let end = night.map { Format.clock($0.end, calendar: calendar) } ?? ""
            headline = "\(Format.hoursMinutes(night?.asleepSeconds ?? 0)) asleep · \(start)–\(end)"
            explanation = sleep.consistency == nil
                ? "Out of 70 for now: regular bedtimes join the score after \(SleepScore.minimumConsistencyNights) nights."
                : "How long, how regular and how unbroken your sleep was."
            parts = scoreParts(sleep, night: night, usual: usual, calendar: calendar)
        case .waiting(let reason):
            let title = night == nil ? "No main sleep last night" : "Last night wasn't recorded by the Watch"
            headline = isToday ? title : "No Sleep score for this day"
            explanation = isToday ? reason.text + "." : "Your Watch has no night of sleep for it."
        }

        let bedtimes = (0..<bedtimeNights).reversed().compactMap { offset -> Bedtime? in
            let earlier = day.adding(days: -offset, calendar: calendar)
            return history[earlier]?.sleep.map {
                let onset = SleepScore.onsetMinutes($0.start, calendar: calendar)
                return Bedtime(day: earlier, onset: onset, wake: onset + $0.end.timeIntervalSince($0.start) / 60, isLast: offset == 0)
            }
        }
        let before = day.adding(days: -1, calendar: calendar)
        let daylight = (1...UsualRange.days).reversed().compactMap { offset -> DayValue? in
            let earlier = before.adding(days: -offset, calendar: calendar)
            return history[earlier]?.daylightMinutes.map { DayValue(day: earlier, value: $0) }
        }
        let disturbances = (0...UsualRange.days).reversed().compactMap { offset -> DayValue? in
            let earlier = day.adding(days: -offset, calendar: calendar)
            return history[earlier]?.breathingDisturbances.map { DayValue(day: earlier, value: $0) }
        }
        let sleepingHeart = (1...UsualRange.days).compactMap { offset -> DayValue? in
            let earlier = day.adding(days: -offset, calendar: calendar)
            return history[earlier]?.sleepingHeartRate.map { DayValue(day: earlier, value: $0) }
        }
        let regularities = SleepRegularity.recent(day, count: UsualRange.days + 1, history: history)
            .map { DayValue(day: $0.day, value: $0.value) }

        return SleepModel(
            day: day,
            outcome: outcome,
            summary: ScoreSummary.sleep(outcome, asleep: night?.asleepSeconds),
            headline: headline,
            explanation: explanation,
            parts: parts,
            stages: stages(night),
            timeline: SleepTimeline.make(night, calendar: calendar),
            need: SleepScore.need(tomorrow, history: history, profile: profile, target: target),
            needRange: SleepScore.needRange(age: profile.age(on: tomorrow)),
            bedtimes: bedtimes,
            usualBedtime: usual,
            regularity: regularities.last { $0.day == day }?.value,
            regularityUsual: UsualRange.make(regularities, before: day, calendar: calendar),
            weekendShift: WeekendShift.minutes(day, history: history),
            daylight: history[before]?.daylightMinutes,
            daylightUsual: UsualRange.make(daylight, before: before, calendar: calendar),
            breathing: history[day]?.breathingDisturbances,
            breathingUsual: UsualRange.make(disturbances, before: day, calendar: calendar),
            breathingNights: disturbances.filter { $0.day > day.adding(days: -breathingSparkNights, calendar: calendar) }.map(\.value),
            night: night?.window,
            sleepingHeartUsual: UsualRange.make(sleepingHeart, before: day, calendar: calendar),
            owedNights: owedNights(before: tomorrow, history: history, target: target)
        )
    }

    /// The nights `SleepScore.need` counts the debt over for the night ending `day`, oldest first.
    static func owedNights(before day: Day, history: ScoreHistory, target: TimeInterval) -> [OwedNight] {
        (1...SleepScore.debtNights).reversed().compactMap { offset -> OwedNight? in
            let earlier = day.adding(days: -offset, calendar: history.calendar)
            return history[earlier]?.sleep.map { OwedNight(day: earlier, asleep: $0.asleepSeconds, difference: $0.asleepSeconds - target) }
        }
    }

    /// "4 of 7 nights short", "No short nights": the panel's headline.
    static func owedHeadline(_ nights: [OwedNight]) -> String {
        let short = nights.filter { $0.difference <= -60 }.count
        return short == 0 ? "No short nights" : "\(short) of \(nights.count) nights short"
    }

    static func scoreParts(_ sleep: SleepScore, night: SleepNight?, usual: Double?, calendar: Calendar) -> [Part] {
        let asleep = night?.asleepSeconds ?? 0
        let consistency: Part
        if let points = sleep.consistency, let night, let usual {
            let onset = SleepScore.onsetMinutes(night.start, calendar: calendar)
            let minutes = Int((onset - usual).rounded())
            let side = minutes == 0 ? "on time" : "\(abs(minutes)) min \(minutes > 0 ? "later" : "earlier")"
            consistency = Part(
                label: "Regular bedtime",
                sub: "Asleep at \(Format.clock(night.start, calendar: calendar)), usual \(Format.clock(minutesAfterNoon: usual)) (\(side))",
                points: points, maximum: 30
            )
        } else {
            consistency = Part(
                label: "Regular bedtime",
                sub: "\(sleep.consistencyNightCount) of \(SleepScore.minimumConsistencyNights) earlier nights · not scored yet",
                points: nil, maximum: 30
            )
        }
        return [
            Part(label: "Time asleep", sub: "\(Format.hoursMinutes(asleep)) of \(Format.hoursMinutes(sleep.need.need)) needed" + needWhy(sleep.need),
                 points: sleep.duration, maximum: 50),
            consistency,
            Part(label: "Interruptions", sub: "\(Format.number((night?.awakeSeconds ?? 0) / 60)) min awake after falling asleep",
                 points: sleep.interruptions, maximum: 20),
        ]
    }

    /// What the last nights left owed. Without a recorded night the debt is unknown, not zero.
    static func debtWords(_ debt: TimeInterval, nights: Int) -> String {
        if nights == 0 { return "No nights recorded, so none is added" }
        if debt < 60 { return "You're caught up" }
        return "You're \(Format.hoursMinutes(debt)) short; tonight makes up a quarter"
    }

    /// Why the need isn't the target: " · 8h target + 1h 12m owed", or naps taken off;
    /// empty within a minute of the target.
    static func needWhy(_ need: SleepScore.Need) -> String {
        let extra = need.need - need.target
        guard abs(extra) >= 60 else { return "" }
        let target = Format.shortDuration(need.target)
        return extra > 0 ? " · \(target) target + \(Format.shortDuration(extra)) owed"
            : " · \(target) target − \(Format.shortDuration(-extra)) napped"
    }

    /// Stage totals, awake last; empty when the night has no stages.
    static func stages(_ night: SleepNight?) -> [Stage] {
        guard let night else { return [] }
        let names = [("Deep", "deep"), ("Core", "core"), ("REM", "rem"), ("Unspecified", "unspecified")]
        let asleep = names.compactMap { name, key -> Stage? in
            guard let seconds = night.stageSeconds[key], seconds > 0 else { return nil }
            return Stage(name: name, seconds: seconds, isAwake: false)
        }
        guard !asleep.isEmpty else { return [] }
        return night.awakeSeconds > 0 ? asleep + [Stage(name: "Awake", seconds: night.awakeSeconds, isAwake: true)] : asleep
    }
}
