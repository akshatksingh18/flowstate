import Foundation

/// The week against WHO's activity advice: 150 minutes of moderate activity or more, plus strength
/// work on 2 days. Minutes are Apple's exercise minutes (each minute at brisk walking or harder,
/// recorded by the Watch); a strength day is one with a lift session or a Health strength workout.
/// Rules: scores.md. Pure.
struct ActivityWeek: Equatable {
    struct DayMinutes: Equatable {
        let day: Day
        /// nil on a day still to come, or without a reading.
        let minutes: Double?
        let isStrength: Bool
        let isToday: Bool
    }

    static let target = 150.0
    static let strengthTarget = 2
    /// `HKWorkoutActivityType` raw values: functional and traditional strength training.
    static let strengthActivities: Set<UInt> = [20, 50]

    let days: [DayMinutes]
    let total: Double
    let strengthDays: Int

    var isMet: Bool { total >= Self.target && strengthDays >= Self.strengthTarget }

    /// The week holding `today`, from `weekday`; nil when no day of it has exercise minutes.
    static func make(history: [DailyInputs], liftDays: Set<Day>, today: Day, weekday: Int, calendar: Calendar = .current) -> ActivityWeek? {
        let byDay = Dictionary(history.map { ($0.day, $0) }, uniquingKeysWith: { first, _ in first })
        let start = today.weekStart(weekday: weekday, calendar: calendar)
        let days = (0..<7).map { offset -> DayMinutes in
            let day = start.adding(days: offset, calendar: calendar)
            let inputs = day <= today ? byDay[day] : nil
            let strength = day <= today
                && (liftDays.contains(day) || inputs?.workouts.contains { strengthActivities.contains($0.activity) } == true)
            return DayMinutes(day: day, minutes: inputs?.exerciseMinutes, isStrength: strength, isToday: day == today)
        }
        guard days.contains(where: { $0.minutes != nil }) else { return nil }
        return ActivityWeek(days: days, total: days.compactMap(\.minutes).reduce(0, +), strengthDays: days.filter(\.isStrength).count)
    }
}
