import Foundation

/// The last finished week beside the one before: Recovery, sleep, Strain and steps on average, the
/// training, the food days, the weight and the rest days, then what the split plans next. For
/// reading, never a verdict: tailored feedback added nothing in a 502-person trial
/// (doi:10.2196/38243). Pure.
struct WeekReview: Equatable {
    struct Row: Equatable {
        let label: String
        let value: String
        let sub: String
    }

    /// "Nov 23 to Nov 29".
    let title: String
    let rows: [Row]
    /// "Your split plans 3 lift sessions."; nil without a split.
    let next: String?

    /// Days the review shows on Today from the week's first day.
    static let todayDays = 2

    /// nil when the week holds nothing to review. `trends` must cover the two weeks before `today`'s.
    static func make(
        trends: TrendsModel, history inputs: [DailyInputs], finished: [LiftWorkout], treadmill: [TreadmillSession] = [],
        splits: [LiftSplit], rest: Set<Day>, today: Day, weekday: Int, units: Units = Units(),
        calendar: Calendar = .current, locale: Locale = .current
    ) -> WeekReview? {
        let start = today.weekStart(weekday: weekday, calendar: calendar).adding(days: -7, calendar: calendar)
        let end = start.adding(days: 6, calendar: calendar)
        let before = start.adding(days: -7, calendar: calendar)
        func week(_ first: Day) -> ClosedRange<Day> { first...first.adding(days: 6, calendar: calendar) }
        func values(_ metric: TrendsModel.Metric, _ first: Day) -> [DayValue] {
            (trends.series[metric] ?? []).filter { week(first).contains($0.day) }
        }
        func number(_ value: Double, digits: Int = 0) -> String { Format.number(value, digits: digits, locale: locale) }

        var rows: [Row] = []
        func average(_ label: String, _ metric: TrendsModel.Metric, _ text: (Double) -> String) {
            guard let now = Statistics.mean(values(metric, start).map(\.value)) else { return }
            let earlier = Statistics.mean(values(metric, before).map(\.value))
            rows.append(Row(label: label, value: text(now),
                            sub: earlier.map { "a day on average · \(text($0)) the week before" } ?? "a day on average"))
        }
        average("Recovery", .recovery) { number($0) }
        average("Sleep", .sleep) { Format.hoursMinutes($0 * 3_600) }
        average("Strain", .strain) { number($0, digits: 1) }
        average("Steps", .steps) { number($0) }

        let health = inputs.filter { week(start).contains($0.day) }.flatMap(\.workouts)
        let own = WorkoutsModel.treadmillRecords(treadmill, inputs: inputs, today: end, calendar: calendar)
            .filter { week(start).contains($0.day) }.map(\.record)
        let lifts = finished.filter { week(start).contains(Day($0.startedAt, calendar: calendar)) }
        if !health.isEmpty || !own.isEmpty || !lifts.isEmpty {
            var parts: [String] = []
            if !health.isEmpty || !own.isEmpty { parts += WorkoutsModel.amounts(health + own, units: units, locale: locale) }
            if !lifts.isEmpty {
                let sets = lifts.reduce(0) { $0 + $1.setCount }
                parts.append("\(LiftText.count(lifts.count, "lift session", "lift sessions")), \(LiftText.count(sets, "set", "sets"))")
            }
            rows.append(Row(label: "Training", value: "\(health.count + own.count + lifts.count)", sub: parts.joined(separator: " · ")))
        }

        let eaten = values(.calories, start)
        if !eaten.isEmpty {
            var sub = "about \(number(Statistics.mean(eaten.map(\.value)) ?? 0)) \(units.energyName) a day"
            if let protein = Statistics.mean(values(.protein, start).map(\.value)) { sub += " and \(number(protein)) g protein" }
            rows.append(Row(label: "Food logged", value: "\(eaten.count) of 7 days", sub: sub))
        }

        if let weight = values(.weight, start).last?.value {
            let unit = trends.units[.weight] ?? ""
            let sub = values(.weight, before).last.map { earlier -> String in
                let change = weight - earlier.value
                if abs(change) < 0.05 { return "7-day average · the same as the week before" }
                return "7-day average · \(change < 0 ? "down" : "up") \(number(abs(change), digits: 1)) from the week before"
            } ?? "7-day average"
            rows.append(Row(label: "Weight", value: "\(number(weight, digits: 1)) \(unit)", sub: sub))
        }

        let resting = rest.filter { week(start).contains($0) }.count
        if resting > 0 {
            rows.append(Row(label: "Rest days", value: "\(resting)", sub: "streaks paused, nothing counted as missed"))
        }
        guard !rows.isEmpty else { return nil }
        let next = splits.isEmpty ? nil : "Your split plans \(LiftText.count(splits.count, "lift session", "lift sessions")) a round."
        return WeekReview(
            title: "\(Format.shortDate(start, calendar: calendar, locale: locale)) to \(Format.shortDate(end, calendar: calendar, locale: locale))",
            rows: rows, next: next
        )
    }

    /// Whether Today offers the review: the week's first `todayDays` days.
    static func isOnToday(_ today: Day, weekday: Int, calendar: Calendar = .current) -> Bool {
        let start = today.weekStart(weekday: weekday, calendar: calendar)
        return today < start.adding(days: todayDays, calendar: calendar)
    }
}
