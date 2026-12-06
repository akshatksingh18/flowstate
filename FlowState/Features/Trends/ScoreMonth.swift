import Foundation

/// One month of a score as a calendar for Trends: each day's value, Recovery's band, and a line
/// counting the month. Pure.
struct ScoreMonth: Equatable {
    let grid: MonthGrid
    let kind: ScoreSummary.Kind
    let values: [Day: Double]
    /// Recovery only.
    let bands: [Day: Recovery.Band]
    let summary: String

    /// The highest a value can be, for shading Sleep and Strain.
    var top: Double { kind == .strain ? 21 : 100 }

    static func make(
        containing day: Day, kind: ScoreSummary.Kind, history inputs: [DailyInputs], profile: Profile, sleepTarget: TimeInterval,
        weekday: Int, today: Day, calendar: Calendar = .current, locale: Locale = .current
    ) -> ScoreMonth {
        let grid = MonthGrid.make(containing: day, weekday: weekday, calendar: calendar, locale: locale)
        let history = ScoreHistory(inputs, calendar: calendar)
        var values: [Day: Double] = [:]
        var bands: [Day: Recovery.Band] = [:]
        // Today's Strain is still adding up, so only finished days count.
        for cell in grid.weeks.joined().compactMap({ $0 }) where cell < today || (cell == today && kind != .strain) {
            switch kind {
            case .recovery:
                if let recovery = Recovery.compute(cell, history: history).value {
                    values[cell] = recovery.score
                    bands[cell] = recovery.band
                }
            case .sleep:
                values[cell] = SleepScore.compute(cell, history: history, profile: profile, target: sleepTarget).value?.score
            case .strain:
                values[cell] = Strain.compute(cell, history: history, profile: profile).value?.strain
            }
        }
        return ScoreMonth(grid: grid, kind: kind, values: values, bands: bands,
                          summary: summary(kind, values: values, bands: bands, calendar: calendar, locale: locale))
    }

    /// "12 high, 9 medium, 3 low"; "Average 82 over 24 nights"; "Average 9.4; hardest Nov 12, 15.2".
    static func summary(_ kind: ScoreSummary.Kind, values: [Day: Double], bands: [Day: Recovery.Band],
                        calendar: Calendar, locale: Locale) -> String {
        guard let average = Statistics.mean(Array(values.values)) else { return "No \(kind.rawValue) this month yet." }
        switch kind {
        case .recovery:
            let counts = [Recovery.Band.green, .yellow, .red].map { band in (band, bands.values.filter { $0 == band }.count) }
            return counts.filter { $0.1 > 0 }.map { "\($0.1) \(ScoreSummary.bandWord($0.0).lowercased())" }.joined(separator: ", ") + "."
        case .sleep:
            return "Average \(Format.number(average, locale: locale)) over \(values.count) \(values.count == 1 ? "night" : "nights")."
        case .strain:
            guard let hardest = values.max(by: { $0.value < $1.value }) else { return "" }
            return "Average \(Format.number(average, digits: 1, locale: locale)); hardest \(Format.shortDate(hardest.key, calendar: calendar, locale: locale)), \(Format.number(hardest.value, digits: 1, locale: locale))."
        }
    }
}
