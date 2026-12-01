import Foundation

/// One calendar month as rows of seven days, for choosing a day. Pure.
struct MonthGrid: Equatable {
    /// Rows of seven; nil outside the month.
    let weeks: [[Day?]]
    /// "November 2026".
    let title: String
    /// The columns' weekday letters, from the week's first day.
    let letters: [String]
    let first: Day
    let last: Day

    /// The month that holds `day`, its weeks starting on `weekday` (1 Sunday ... 7 Saturday).
    static func make(containing day: Day, weekday: Int, calendar: Calendar = .current, locale: Locale = .current) -> MonthGrid {
        let first = Day(year: day.year, month: day.month, day: 1)
        let count = calendar.range(of: .day, in: .month, for: first.start(calendar: calendar))?.count ?? 30
        let last = Day(year: day.year, month: day.month, day: count)
        let lead = (calendar.component(.weekday, from: first.start(calendar: calendar)) - weekday + 7) % 7
        var cells: [Day?] = Array(repeating: nil, count: lead)
        cells += (1...count).map { Day(year: day.year, month: day.month, day: $0) }
        while !cells.count.isMultiple(of: 7) { cells.append(nil) }
        let weeks = stride(from: 0, to: cells.count, by: 7).map { Array(cells[$0..<($0 + 7)]) }
        let style = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone).month(.wide).year()
        var named = calendar
        named.locale = locale
        let symbols = named.veryShortStandaloneWeekdaySymbols
        return MonthGrid(
            weeks: weeks, title: first.start(calendar: calendar).formatted(style),
            letters: (0..<7).map { symbols[(weekday - 1 + $0) % 7] }, first: first, last: last
        )
    }

    /// The month's days that have a Recovery, with its band.
    func bands(_ inputs: [DailyInputs], calendar: Calendar = .current) -> [Day: Recovery.Band] {
        let history = ScoreHistory(inputs, calendar: calendar)
        var bands: [Day: Recovery.Band] = [:]
        for day in weeks.joined().compactMap({ $0 }) {
            if let recovery = Recovery.compute(day, history: history).value { bands[day] = recovery.band }
        }
        return bands
    }
}
