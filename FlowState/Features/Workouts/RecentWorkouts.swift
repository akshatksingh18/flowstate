import Foundation

/// The seven days up to today: which had a workout, and how the total compares with a usual week.
struct RecentWorkouts: Equatable {
    struct DayMark: Equatable {
        let day: Day
        let label: String
        /// The day's longest workout; nil without one.
        let activity: UInt?
        let seconds: TimeInterval
    }

    static let dayCount = 7
    /// The weeks before, averaged for "your usual".
    static let usualWeeks = 4

    let days: [DayMark]
    var duration: TimeInterval { days.reduce(0) { $0 + $1.seconds } }
    var activeDays: Int { days.filter { $0.activity != nil }.count }

    let headline: String
    let detail: String?
    var context: String?

    /// `extra` holds the days' own sessions that are no Health workout (a treadmill session).
    static func make(_ inputs: [DailyInputs], extra: [Day: [WorkoutRecord]] = [:], today: Day, units: Units, calendar: Calendar,
                     locale: Locale) -> RecentWorkouts {
        let byDay = Dictionary(inputs.map { ($0.day, $0.workouts) }, uniquingKeysWith: { first, _ in first })
            .merging(extra) { health, own in health + own }
        let marks = (0..<dayCount).reversed().map { (back: Int) -> DayMark in
            let day = today.adding(days: -back, calendar: calendar)
            let longest = (byDay[day] ?? []).max { WorkoutsModel.seconds([$0]) < WorkoutsModel.seconds([$1]) }
            // The last mark reads Today, so the rolling days aren't taken for the calendar week below.
            let label = back == 0 ? "Today" : Format.weekday(day, calendar: calendar, locale: locale)
            return DayMark(day: day, label: label, activity: longest?.activity, seconds: WorkoutsModel.seconds(byDay[day] ?? []))
        }
        let records = marks.flatMap { byDay[$0.day] ?? [] }
        guard !records.isEmpty else {
            let last = byDay.filter { $0.key <= today && !$0.value.isEmpty }.map(\.key).max()
            return RecentWorkouts(days: marks, headline: "No workouts in the last \(dayCount) days",
                                  detail: last.map { "Your last was \(Format.shortDate($0, calendar: calendar, locale: locale))." })
        }
        var parts = WorkoutsModel.amounts(records, units: units, locale: locale)
        if let usual = usualSeconds(inputs, extra: extra, today: today, calendar: calendar) {
            parts.append(comparison(WorkoutsModel.seconds(records), usual: usual))
        }
        return RecentWorkouts(days: marks, headline: "\(records.count) \(records.count == 1 ? "workout" : "workouts") in the last \(dayCount) days",
                              detail: parts.joined(separator: " · "),
                              context: (["\(records.count) \(records.count == 1 ? "workout" : "workouts")"] + parts.dropFirst()).joined(separator: " · "))
    }

    /// Workout time in an average week of the four before these seven days; nil when the history is
    /// shorter than that or holds no workout there.
    static func usualSeconds(_ inputs: [DailyInputs], extra: [Day: [WorkoutRecord]] = [:], today: Day, calendar: Calendar) -> Double? {
        let end = today.adding(days: -dayCount, calendar: calendar)
        let start = end.adding(days: 1 - usualWeeks * 7, calendar: calendar)
        guard let first = inputs.map(\.day).min(), first <= start else { return nil }
        let own = extra.filter { $0.key >= start && $0.key <= end }.flatMap(\.value)
        let total = WorkoutsModel.seconds(inputs.filter { $0.day >= start && $0.day <= end }.flatMap(\.workouts) + own)
        return total > 0 ? total / Double(usualWeeks) : nil
    }

    static func comparison(_ seconds: Double, usual: Double) -> String {
        if seconds < usual * 0.8 { return "less than your usual" }
        return seconds > usual * 1.2 ? "more than your usual" : "about your usual"
    }
}
