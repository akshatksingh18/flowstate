import Foundation

/// A labelled value on a score page.
struct Reading: Equatable {
    let label: String
    let sub: String?
    let value: String
    let unit: String
    /// Where the value sits in your range, for a small bar; nil without one.
    var range: RangeMark? = nil
}

/// A value against its range, in one unit.
struct RangeMark: Equatable {
    let low: Double
    let high: Double
    let value: Double
    let isOut: Bool
}

/// A value on a day, for the charts.
struct DayValue: Equatable {
    let day: Day
    let value: Double
}

/// Everything the Recovery page shows for the night that ended on `day`.
struct RecoveryModel: Equatable {
    struct Driver: Equatable {
        let label: String
        let sub: String
        let change: String
        let share: Double
    }

    struct ScoreDay: Equatable {
        let day: Day
        let score: Double
        let band: Recovery.Band
    }

    static let chartDays = 30

    let day: Day
    let outcome: ScoreOutcome<Recovery>
    let summary: ScoreSummary
    let headline: String
    let explanation: String
    let drivers: [Driver]
    /// The night's vitals against your range.
    let lastNight: [Reading]
    /// Vitals that count and sit outside their range, and how many had a range.
    let outside: Int
    let ranged: Int
    /// ms each night, oldest first.
    let hrv: [DayValue]
    /// ms, the geometric mean of each night and the six before it.
    let hrvMean: [DayValue]
    let hrvUsual: UsualRange?
    let scores: [ScoreDay]

    /// `isToday` only changes the wording: a past day reads as past.
    static func make(
        history inputs: [DailyInputs], day: Day, isToday: Bool = true, calendar: Calendar = .current
    ) -> RecoveryModel {
        let history = ScoreHistory(inputs, calendar: calendar)
        let outcome = Recovery.compute(day, history: history)
        let summary = ScoreSummary.recovery(outcome)
        let days = (0..<chartDays).reversed().map { day.adding(days: -$0, calendar: calendar) }

        let hrv = days.compactMap { day in history[day].flatMap(hrvValue).map { DayValue(day: day, value: $0) } }
        let hrvMean = days.compactMap { day -> DayValue? in
            guard history[day].flatMap(hrvValue) != nil else { return nil }
            let week = ([history[day]] + history.prior(6, before: day)).compactMap { $0.flatMap(Recovery.Input.hrv.value) }
            return Statistics.mean(week).map { DayValue(day: day, value: exp($0)) }
        }
        let nights = (1...UsualRange.days).reversed().compactMap { offset -> DayValue? in
            let night = day.adding(days: -offset, calendar: calendar)
            return history[night].flatMap(hrvValue).map { DayValue(day: night, value: $0) }
        }
        let usual = UsualRange.make(nights, before: day, logarithmic: true, calendar: calendar)
        let scores = days.compactMap { day in
            Recovery.compute(day, history: history).value.map { ScoreDay(day: day, score: $0.score, band: $0.band) }
        }

        let verb = isToday ? "is" : "was"
        var headline = "Recovery"
        var explanation = ""
        var drivers: [Driver] = []
        switch outcome {
        case .ready(let recovery):
            headline = ScoreSummary.bandTitle(recovery.band)
            let low = Format.number(Recovery.score(z: -Recovery.bandZ))
            let high = Format.number(Recovery.score(z: Recovery.bandZ))
            explanation = "How ready your body \(isToday ? "is today" : "was"). Medium is \(low)–\(high)."
            if let hrv = recovery.contributions.first(where: { $0.input == .hrv }), hrv.usual > 0 {
                let percent = (hrv.value / hrv.usual - 1) * 100
                let rounded = Int(percent.rounded())
                explanation += rounded == 0
                    ? " HRV \(verb) at your usual."
                    : " HRV \(verb) \(abs(rounded))% \(rounded > 0 ? "above" : "below") your usual."
            }
            drivers = recovery.contributions.map(driver)
        case .waiting(.calibrating(_, let have, let need)):
            headline = "Recovery starts after \(need) nights"
            explanation = "\(have) night\(have == 1 ? "" : "s") so far, about \(max(0, need - have)) to go. "
                + "Wear your Watch to bed so FlowState learns what is normal for you."
        case .waiting(let reason):
            headline = isToday ? "No Recovery for last night" : "No Recovery for this day"
            explanation = isToday ? reason.text + "." : pastReason(reason)
        }

        let vitals = Vitals.read(day, history: history)
        return RecoveryModel(
            day: day, outcome: outcome, summary: summary, headline: headline, explanation: explanation,
            drivers: drivers, lastNight: vitals.map(row), outside: Vitals.outside(vitals).count,
            ranged: vitals.filter { $0.kind.counts && $0.side != nil }.count,
            hrv: hrv, hrvMean: hrvMean, hrvUsual: usual, scores: scores
        )
    }

    /// Why a past day has no score.
    static func pastReason(_ reason: Waiting) -> String {
        reason == Recovery.noNight ? "Your Watch has no night of sleep for it." : reason.text + "."
    }

    private static func hrvValue(_ inputs: DailyInputs) -> Double? {
        Recovery.Input.hrv.value(inputs).map { exp($0) }
    }

    static func name(_ input: Recovery.Input) -> String {
        switch input {
        case .hrv: "HRV"
        case .sleepingHeartRate: "Sleeping heart rate"
        case .sleep: "Sleep"
        case .respiratoryRate: "Breathing rate"
        case .wristTemperature: "Wrist temperature"
        }
    }

    /// A value in the input's display unit: ms, bpm, a duration (from minutes), /min, °C.
    static func text(_ input: Recovery.Input, _ value: Double) -> String {
        switch input {
        case .hrv: "\(Format.number(value)) ms"
        case .sleepingHeartRate: "\(Format.number(value)) bpm"
        case .sleep: Format.hoursMinutes(value * 60)
        case .respiratoryRate: "\(Format.number(value, digits: 1)) /min"
        case .wristTemperature: "\(Format.number(value, digits: 2)) °C"
        }
    }

    static func driver(_ part: Recovery.Contribution) -> Driver {
        let difference = part.value - part.usual
        let change: String
        switch part.input {
        case .hrv:
            change = part.usual > 0 ? "\(Format.signed((part.value / part.usual - 1) * 100))%" : "—"
        case .sleepingHeartRate:
            change = "\(Format.signed(difference)) bpm"
        case .sleep:
            change = Format.signedDuration(difference * 60)
        case .respiratoryRate:
            change = part.share < 0 ? "\(Format.signed(difference, digits: 1)) /min" : "normal"
        case .wristTemperature:
            change = part.share < 0 ? "\(Format.signed(difference, digits: 2)) °C" : "normal"
        }
        return Driver(
            label: name(part.input),
            sub: "\(text(part.input, part.value)) · usual \(text(part.input, part.usual))",
            change: change,
            share: part.share
        )
    }

    /// A vital as a row: its value (wrist temperature as a change from your middle), and your range.
    static func row(_ vital: Vitals.Reading) -> Reading {
        let (digits, unit): (Int, String) = switch vital.kind {
        case .sleepingHeartRate: (0, "bpm")
        case .hrv: (0, "ms")
        case .breathing: (1, "/min")
        case .temperature: (1, "°C")
        case .oxygen: (0, "%")
        }
        let context = vital.kind.counts ? "" : " · context only, read to ±4%"
        guard let low = vital.low, let high = vital.high, let center = vital.center else {
            let value = vital.kind == .temperature ? Format.number(vital.value, digits: 2) : Format.number(vital.value, digits: digits)
            let sub = vital.kind.counts ? "Your range shows after \(Vitals.minimumNights) nights" : "Context only, read to ±4%"
            return Reading(label: vital.kind.rawValue, sub: sub, value: value, unit: unit)
        }
        let mark = RangeMark(low: low, high: high, value: vital.value, isOut: vital.isOut)
        if vital.kind == .temperature {
            let from = Format.signed(low - center, digits: 1), to = Format.signed(high - center, digits: 1)
            return Reading(label: vital.kind.rawValue, sub: "Your range \(from) to \(to)", value: Format.signed(vital.value - center, digits: 1),
                           unit: unit, range: mark)
        }
        return Reading(label: vital.kind.rawValue,
                       sub: "Your range \(Format.number(low, digits: digits))–\(Format.number(high, digits: digits))" + context,
                       value: Format.number(vital.value, digits: digits), unit: unit, range: mark)
    }
}
