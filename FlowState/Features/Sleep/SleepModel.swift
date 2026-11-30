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

    struct Bedtime: Equatable {
        let day: Day
        /// Minutes after noon the sleep began.
        let onset: Double
        let isLast: Bool
    }

    static let bedtimeNights = 14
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
    /// Tonight's need: for the night that ends tomorrow.
    let need: SleepScore.Need
    let needRange: ClosedRange<Double>
    let bedtimes: [Bedtime]
    /// Minutes after noon, the median of the earlier nights; nil until there are enough.
    let usualBedtime: Double?

    static func make(
        history inputs: [DailyInputs], profile: Profile, today: Day, target: TimeInterval, calendar: Calendar = .current
    ) -> SleepModel {
        let history = ScoreHistory(inputs, calendar: calendar)
        let outcome = SleepScore.compute(today, history: history, profile: profile, target: target)
        let night = history[today]?.sleep
        let tomorrow = today.adding(days: 1, calendar: calendar)
        let prior = history.prior(SleepScore.consistencyNights, before: today).compactMap(\.sleep)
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
                ? "Out of 70 until consistency has \(SleepScore.minimumConsistencyNights) earlier nights, then out of 100."
                : "Duration, consistency and interruptions, the same split as Apple's score."
            parts = scoreParts(sleep, night: night, usual: usual, calendar: calendar)
        case .waiting(let reason):
            headline = night == nil ? "No main sleep last night" : "Last night wasn't recorded by the Watch"
            explanation = reason.text + "."
        }

        let bedtimes = (0..<bedtimeNights).reversed().compactMap { offset -> Bedtime? in
            let day = today.adding(days: -offset, calendar: calendar)
            return history[day]?.sleep.map {
                Bedtime(day: day, onset: SleepScore.onsetMinutes($0.start, calendar: calendar), isLast: offset == 0)
            }
        }

        return SleepModel(
            day: today,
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
            usualBedtime: usual
        )
    }

    static func scoreParts(_ sleep: SleepScore, night: SleepNight?, usual: Double?, calendar: Calendar) -> [Part] {
        let asleep = night?.asleepSeconds ?? 0
        let consistency: Part
        if let points = sleep.consistency, let night, let usual {
            let onset = SleepScore.onsetMinutes(night.start, calendar: calendar)
            let minutes = Int((onset - usual).rounded())
            let side = minutes == 0 ? "on time" : "\(abs(minutes)) min \(minutes > 0 ? "later" : "earlier")"
            consistency = Part(
                label: "Consistency",
                sub: "Asleep at \(Format.clock(night.start, calendar: calendar)), usual \(Format.clock(minutesAfterNoon: usual)) (\(side))",
                points: points, maximum: 30
            )
        } else {
            consistency = Part(
                label: "Consistency",
                sub: "\(sleep.consistencyNightCount) of \(SleepScore.minimumConsistencyNights) earlier nights · not scored yet",
                points: nil, maximum: 30
            )
        }
        return [
            Part(label: "Duration", sub: "\(Format.hoursMinutes(asleep)) asleep of \(Format.hoursMinutes(sleep.need.need)) need",
                 points: sleep.duration, maximum: 50),
            consistency,
            Part(label: "Interruptions", sub: "\(Format.number((night?.awakeSeconds ?? 0) / 60)) min awake after falling asleep",
                 points: sleep.interruptions, maximum: 20),
        ]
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
