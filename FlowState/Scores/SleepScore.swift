import Foundation

/// Sleep, 0–100, for the main sleep that ended on a day: duration against the night's need (50),
/// bedtime consistency (30) and time awake after falling asleep (20), Apple's split. Stages are
/// not scored. Rules and sources: architecture.md, Scores.
struct SleepScore: Equatable {
    static let version = 1
    static let defaultTarget: TimeInterval = 8 * 3600
    static let debtNights = 7
    static let consistencyNights = 13
    static let minimumConsistencyNights = 5

    struct Need: Equatable {
        /// s, your target
        let target: TimeInterval
        /// s short of the target over the prior 7 nights
        let debt: TimeInterval
        /// s napped the day before
        let naps: TimeInterval
        /// s: target + debt / 4 − naps, inside the age range
        let need: TimeInterval
    }

    let score: Double
    let duration: Double
    /// Nil until 5 prior nights; the score is then the other parts out of 70.
    let consistency: Double?
    /// Prior nights the usual bedtime came from.
    let consistencyNightCount: Int
    /// Minutes between the night's sleep onset and the usual one.
    let onsetOffset: Double?
    let interruptions: Double
    let need: Need

    /// Hours the need may range over at an age: the National Sleep Foundation's "may be
    /// appropriate" bounds; the 26–64 range when the age is unknown.
    static func needRange(age: Int?) -> ClosedRange<Double> {
        guard let age else { return 6...10 }
        if age < 26 { return 6...11 }
        if age < 65 { return 6...10 }
        return 5...9
    }

    /// Full points up to `full`, none from `zero`, linear between.
    static func points(_ maximum: Double, _ value: Double, full: Double, zero: Double) -> Double {
        maximum * min(1, max(0, (zero - value) / (zero - full)))
    }

    /// Minutes after noon the sleep began, so bedtimes either side of midnight compare directly.
    static func onsetMinutes(_ date: Date, calendar: Calendar) -> Double {
        let parts = calendar.dateComponents([.hour, .minute, .second], from: date)
        let minutes = Double((parts.hour ?? 0) * 60 + (parts.minute ?? 0)) + Double(parts.second ?? 0) / 60
        return (minutes + 720).truncatingRemainder(dividingBy: 1440)
    }

    static func compute(
        _ day: Day, history: ScoreHistory, profile: Profile, target: TimeInterval = SleepScore.defaultTarget
    ) -> ScoreOutcome<SleepScore> {
        guard let night = history[day]?.sleep, night.fromWatch else {
            return .waiting(.missing("a main sleep recorded by the Watch"))
        }
        let calendar = history.calendar
        let need = need(day, history: history, profile: profile, target: target)
        let duration = 50 * min(1, night.asleepSeconds / need.need)

        let onsets = history.prior(consistencyNights, before: day).compactMap(\.sleep)
            .map { onsetMinutes($0.start, calendar: calendar) }
        let onset = onsetMinutes(night.start, calendar: calendar)
        let offset = onsets.count >= minimumConsistencyNights ? Statistics.median(onsets).map { abs(onset - $0) } : nil
        let consistency = offset.map { points(30, $0, full: 15, zero: 150) }
        let interruptions = points(20, night.awakeSeconds / 60, full: 10, zero: 70)
        let score = consistency.map { duration + $0 + interruptions } ?? (duration + interruptions) / 70 * 100
        return .ready(SleepScore(
            score: score,
            duration: duration,
            consistency: consistency,
            consistencyNightCount: onsets.count,
            onsetOffset: offset,
            interruptions: interruptions,
            need: need
        ))
    }

    /// The need for the night that ends on `day`: the target, plus a quarter of the shortfall
    /// over the 7 nights before, minus the naps of the day before, inside the age range.
    static func need(_ day: Day, history: ScoreHistory, profile: Profile, target: TimeInterval) -> Need {
        let calendar = history.calendar
        let debt = history.prior(debtNights, before: day).compactMap(\.sleep)
            .reduce(0) { $0 + max(0, target - $1.asleepSeconds) }
        let naps = history[day.adding(days: -1, calendar: calendar)]?.napSeconds ?? 0
        let range = needRange(age: profile.age(on: day))
        let need = min(range.upperBound * 3600, max(range.lowerBound * 3600, target + debt / 4 - naps))
        return Need(target: target, debt: debt, naps: naps, need: need)
    }
}
