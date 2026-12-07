import Foundation

/// Today's suggestion from Recovery's band, with this week's harder days as context. A suggestion,
/// never a rule: training to daily readiness did a little better than a fixed plan in trials. Shown
/// on today until evening. Pure.
struct TodayPlan: Equatable {
    let band: Recovery.Band
    /// "Keep it easy or moderate"
    let title: String
    /// "Recovery 58 is medium. 2 days this week were harder than your usual (Tue, Thu)."
    let sub: String

    static func make(recovery: Recovery, hardDays: [Day], calendar: Calendar = .current, locale: Locale = .current) -> TodayPlan {
        let score = Format.number(recovery.score, locale: locale)
        let title: String
        var sub: String
        switch recovery.band {
        case .green:
            title = "A hard session fits"
            sub = "Recovery \(score) is high."
        case .yellow:
            title = "Keep it easy or moderate"
            sub = "Recovery \(score) is medium."
        case .red:
            title = "Rest counts today"
            sub = "Recovery \(score) is low; a walk or easy mobility is plenty."
        }
        if !hardDays.isEmpty {
            let names = hardDays.map { Format.weekday($0, calendar: calendar, locale: locale) }.joined(separator: ", ")
            sub += hardDays.count == 1
                ? " 1 day this week was harder than your usual (\(names))."
                : " \(hardDays.count) days this week were harder than your usual (\(names))."
        }
        return TodayPlan(band: recovery.band, title: title, sub: sub)
    }

    /// The days from the week's first day to yesterday whose Strain went above your usual range.
    static func hardDays(_ week: ScoreWeek, today: Day, weekday: Int, calendar: Calendar = .current) -> [Day] {
        guard let usual = week.usual else { return [] }
        let start = today.weekStart(weekday: weekday, calendar: calendar)
        return week.values.filter { $0.day >= start && $0.day < today && usual.place($0.value) == .above }.map(\.day)
    }
}
