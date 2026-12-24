import Foundation

/// A calendar year added up for Trends: Recovery month by month, the best month, running, lifting,
/// sleep and the weight change, each line only when the year has its data. The current year counts
/// up to yesterday. Pure.
struct YearReview: Equatable {
    struct Month: Equatable {
        /// "J"
        let label: String
        let name: String
        /// The month's average Recovery; nil with fewer than `minimumDays` scored days.
        let recovery: Double?
    }

    /// Scored days a month needs before its average is shown or can be the best.
    static let minimumDays = 10

    let year: Int
    /// "2026", or "2026 so far".
    let title: String
    /// "365 days, 331 nights with your Watch".
    let sub: String
    let months: [Month]
    let lines: [MonthReview.Line]
    /// Shown without any lines; today's own records don't count yet in the current year.
    var empty: String { title == "\(year)" ? "Nothing was recorded this year." : "Nothing to add up yet. Your year counts up to yesterday." }

    /// The year to offer on Trends: last year in January, this year after.
    static func offered(today: Day) -> Int { today.month == 1 ? today.year - 1 : today.year }

    static func make(
        year: Int, today: Day, history inputs: [DailyInputs], lifts: [LiftWorkout], weights: [WeightReading], profile: Profile,
        units: Units, massUnit: MassUnit, calendar: Calendar = .current, locale: Locale = .current
    ) -> YearReview {
        let first = Day(year: year, month: 1, day: 1)
        let end = Day(year: year, month: 12, day: 31)
        let last = min(end, today.adding(days: -1, calendar: calendar))
        var days: [Day] = []
        var day = first
        while day <= last { days.append(day); day = day.adding(days: 1, calendar: calendar) }
        let history = ScoreHistory(inputs, calendar: calendar)
        let count = MonthReview.count
        var lines: [MonthReview.Line] = []

        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.calendar = calendar
        var names: [String] = formatter.standaloneMonthSymbols ?? []
        var letters: [String] = formatter.veryShortStandaloneMonthSymbols ?? []
        if names.count != 12 || letters.count != 12 { names = (1...12).map { "\($0)" }; letters = names }
        let recoveries = days.compactMap { day in Recovery.compute(day, history: history).value.map { (day.month, $0.score) } }
        let months = (1...12).map { month -> Month in
            let scores = recoveries.filter { $0.0 == month }.map(\.1)
            return Month(label: letters[month - 1], name: names[month - 1],
                         recovery: scores.count >= minimumDays ? Statistics.mean(scores) : nil)
        }
        if let best = months.filter({ $0.recovery != nil }).max(by: { ($0.recovery ?? 0) < ($1.recovery ?? 0) }), let score = best.recovery {
            lines.append(.init(label: "Best month", sub: "\(best.name) · Recovery averaged \(Format.number(score, locale: locale))",
                               value: Format.number(score, locale: locale), unit: "average"))
        }

        let runs = days.flatMap { day in (history[day]?.workouts ?? []).map { (day, $0) } }
            .filter { $0.1.activity == WorkoutRecord.running && ($0.1.distance ?? 0) > 0 }
        if let longest = runs.max(by: { ($0.1.distance ?? 0) < ($1.1.distance ?? 0) }), let metres = longest.1.distance {
            let total = runs.compactMap(\.1.distance).reduce(0, +)
            let date = Format.shortDate(longest.0, calendar: calendar, locale: locale)
            lines.append(.init(label: "Running",
                               sub: "\(count(runs.count, "run", "runs")) · longest \(units.distanceText(metres, digits: 1, locale: locale)) \(units.distanceName) on \(date)",
                               value: units.distanceText(total, digits: 0, locale: locale), unit: units.distanceName))
        }

        let sessions = lifts.filter { !$0.isActive && Day($0.startedAt, calendar: calendar) >= first && Day($0.startedAt, calendar: calendar) <= last }
        if !sessions.isEmpty {
            let records = sessions.reduce(0) { $0 + LiftProgress.records(in: $1, earlier: lifts).count }
            let sets = sessions.reduce(0) { $0 + $1.setCount }
            lines.append(.init(label: "Lifting", sub: count(sessions.count, "session", "sessions") + (records == 0 ? "" : " · \(count(records, "record", "records"))"),
                               value: Format.number(Double(sets), locale: locale), unit: "sets"))
        }

        let nights = days.compactMap { history[$0]?.sleep }.filter(\.fromWatch)
        if let asleep = Statistics.mean(nights.map(\.asleepSeconds)) {
            lines.append(.init(label: "Sleep", sub: "Average night · \(count(nights.count, "night", "nights")) with your Watch",
                               value: Format.hoursMinutes(asleep), unit: ""))
        }

        if let change = MonthReview.weightChange(weights, first: first, last: last, calendar: calendar) {
            let value = massUnit.value(fromKilograms: change)
            let shown = Format.number(abs(value), digits: 1, locale: locale)
            lines.append(.init(label: "Weight", sub: "First \(MonthReview.weightDays) days' average to the last \(MonthReview.weightDays) days'",
                               value: (shown == Format.number(0, digits: 1, locale: locale) ? "" : value < 0 ? Format.minus : "+") + shown,
                               unit: massUnit.rawValue))
        }

        return YearReview(year: year, title: last < end ? "\(year) so far" : "\(year)",
                          sub: "\(count(days.count, "day", "days")), \(count(nights.count, "night", "nights")) with your Watch",
                          months: months, lines: lines)
    }
}
