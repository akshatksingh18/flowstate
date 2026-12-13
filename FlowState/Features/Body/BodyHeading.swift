import Foundation

/// Where the weight is heading, in words: the last four weeks against the body goal, and when that
/// trend reaches the goal weight.
enum BodyHeading {
    /// A trend flatter than this, in kg per week, reaches nothing worth dating.
    static let flat = 0.05
    /// A date further out than this is too far to guess.
    static let maximumWeeks = 104.0

    /// Under the body-fat line: why it is a direction, not a number.
    static let bodyFatLimit = "The averages of your first and last readings. A scale can miss fat mass by 2–4 kg, so trust the direction more than the number."

    /// "Down from 22.9% to 22.1% over 4 weeks." or "Level at about 22.3% over 5 weeks."
    static func bodyFat(_ trend: BodyFat.Trend, locale: Locale = .current) -> String {
        let from = Format.number(trend.from, digits: 1, locale: locale), to = Format.number(trend.to, digits: 1, locale: locale)
        let change = trend.to - trend.from
        if abs(change) < BodyFat.level { return "Level at about \(to)% over \(trend.weeks) weeks." }
        return "\(change < 0 ? "Down" : "Up") from \(from)% to \(to)% over \(trend.weeks) weeks."
    }

    /// "Within 1.4 kg of where your cut ended, 80 kg." or, from 1.4 kg up, a word; from 2.3 kg, the
    /// trial's point.
    static func keepItOff(_ state: KeepItOff.State, unit: MassUnit, locale: Locale = .current) -> String {
        let ended = "\(weight(state.ended, unit, locale: locale)) \(unit.rawValue)"
        func amount(_ kilograms: Double) -> String {
            "\(Format.number(unit.value(fromKilograms: abs(kilograms)), digits: 1, locale: locale)) \(unit.rawValue)"
        }
        switch state.zone {
        case .holding where state.gain <= -KeepItOff.word: return "Down \(amount(state.gain)) since your cut ended at \(ended)."
        case .holding: return "Within \(amount(KeepItOff.word)) of where your cut ended, \(ended)."
        case .word: return "Up \(amount(state.gain)) since your cut ended at \(ended); worth a look at what changed."
        case .act: return "Up \(amount(state.gain)) since your cut ended at \(ended), where a maintenance trial started cutting again."
        }
    }

    /// "Down 0.2 kg a week. Right on your goal."
    static func trend(_ trend: BodyProgress.Trend?, phase: GoalPhase?, unit: MassUnit, locale: Locale = .current) -> String {
        guard let perWeek = trend?.perWeek else { return "Weigh in on four days across two weeks to see your trend." }
        let amount = Self.amount(perWeek, unit, locale: locale)
        let now = amount.map { "\(perWeek < 0 ? "Down" : "Up") \($0) a week." } ?? "Holding steady."
        return [now, against(perWeek, isSteady: amount == nil, phase: phase, unit: unit, locale: locale)].compactMap { $0 }.joined(separator: " ")
    }

    private static func against(_ perWeek: Double, isSteady: Bool, phase: GoalPhase?, unit: MassUnit, locale: Locale) -> String? {
        guard let phase else { return nil }
        if phase.phase == .maintain {
            return abs(perWeek) <= BodyProgress.maintainTolerance ? "Right on your goal." : "Your goal is to hold steady."
        }
        guard let rate = phase.ratePerWeek, let planned = amount(rate, unit, locale: locale) else { return nil }
        if abs(perWeek - rate) <= max(0.1, 0.25 * abs(rate)) { return "Right on your goal." }
        if isSteady || (perWeek < 0) != (rate < 0) { return "Your goal is \(rate < 0 ? "down" : "up") \(planned) a week." }
        return abs(perWeek) < abs(rate) ? "Slower than your goal." : "Faster than your goal."
    }

    /// "0.2 kg"; nil when it rounds to nothing.
    private static func amount(_ kilograms: Double, _ unit: MassUnit, locale: Locale) -> String? {
        let shown = abs(unit.value(fromKilograms: kilograms))
        return shown < 0.05 ? nil : "\(Format.number(shown, digits: 1, locale: locale)) \(unit.rawValue)"
    }

    /// The weight the goal ends at: the one typed, else where its rate leads by its end day.
    static func goalWeight(_ phase: GoalPhase?, readings: [WeightReading], calendar: Calendar = .current) -> Double? {
        guard let phase, phase.phase != .maintain else { return nil }
        if let typed = phase.targetKilograms { return typed }
        return phase.endDay.flatMap { BodyProgress.target(on: $0, phase: phase, readings: readings, calendar: calendar) }
    }

    /// "At this rate you reach 77 kg around Jan 18 (estimate)."; nil when the trend doesn't lead there.
    static func arrival(_ trend: BodyProgress.Trend?, from kilograms: Double?, phase: GoalPhase?, readings: [WeightReading], today: Day,
                        unit: MassUnit, calendar: Calendar = .current, locale: Locale = .current) -> String? {
        guard let phase, let kilograms, let goal = goalWeight(phase, readings: readings, calendar: calendar) else { return nil }
        let name = "\(weight(goal, unit, locale: locale)) \(unit.rawValue)"
        if phase.phase == .cut ? kilograms <= goal : kilograms >= goal { return "You've reached \(name)." }
        guard let perWeek = trend?.perWeek, abs(perWeek) >= flat else { return nil }
        let weeks = (goal - kilograms) / perWeek
        guard weeks > 0, weeks <= maximumWeeks else { return nil }
        let day = today.adding(days: Int((weeks * 7).rounded(.up)), calendar: calendar)
        let date = Format.shortDate(day, calendar: calendar, locale: locale)
        return "At this rate you reach \(name) around \(weeks > 40 ? "\(date), \(day.year)" : date) (estimate)."
    }

    /// "77", or "77.5".
    static func weight(_ kilograms: Double, _ unit: MassUnit, locale: Locale = .current) -> String {
        let shown = (unit.value(fromKilograms: kilograms) * 10).rounded() / 10
        return Format.number(shown, digits: shown == shown.rounded() ? 0 : 1, locale: locale)
    }
}
