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
    /// "Strain to aim for: 8.5–12.0 · 9.7 so far"; nil until Strain has a usual range.
    var aim: String? = nil

    /// `usual` is Strain's usual range, `strain` today's so far.
    static func make(recovery: Recovery, hardDays: [Day], usual: UsualRange? = nil, strain: Double? = nil,
                     calendar: Calendar = .current, locale: Locale = .current) -> TodayPlan {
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
        return TodayPlan(band: recovery.band, title: title, sub: sub,
                         aim: aim(recovery.band, usual: usual, soFar: strain, locale: locale))
    }

    /// The Strain that fits the band, from your own usual range: its top half on a green day, its
    /// bottom half on a yellow one, under it on a red one; with today's so far against it. Nil
    /// without a usual range, or on a red day when the range starts at 0.
    static func aim(_ band: Recovery.Band, usual: UsualRange?, soFar: Double?, locale: Locale = .current) -> String? {
        guard let usual else { return nil }
        let middle = (usual.low + usual.high) / 2
        let number = { (value: Double) in Format.number(value, digits: 1, locale: locale) }
        let bounds: (low: Double, high: Double)
        switch band {
        case .green: bounds = (middle, usual.high)
        case .yellow: bounds = (usual.low, middle)
        case .red:
            guard usual.low > 0 else { return nil }
            bounds = (0, usual.low)
        }
        let range = band == .red ? "under \(number(bounds.high))" : "\(number(bounds.low))–\(number(bounds.high))"
        guard let soFar else { return "Strain to aim for: \(range)" }
        let place = soFar > bounds.high ? ", past it" : soFar >= bounds.low && band != .red ? ", in it" : ""
        return "Strain to aim for: \(range) · \(number(soFar)) so far\(place)"
    }

    /// The days from the week's first day to yesterday whose Strain went above your usual range.
    static func hardDays(_ week: ScoreWeek, today: Day, weekday: Int, calendar: Calendar = .current) -> [Day] {
        guard let usual = week.usual else { return [] }
        let start = today.weekStart(weekday: weekday, calendar: calendar)
        return week.values.filter { $0.day >= start && $0.day < today && usual.place($0.value) == .above }.map(\.day)
    }
}
