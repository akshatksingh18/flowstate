import Foundation

/// How much later sleep sits on weekend nights than on weeknights, as the shift in the middle of
/// the main sleep (social jetlag; Roenneberg). Weekend nights end on Saturday or Sunday; the rest
/// are weeknights. Context only, never scored. Pure.
enum WeekendShift {
    /// Nights read, ending the day.
    static let nights = 28
    static let minimumWeekend = 4
    static let minimumWeekdays = 8
    /// A shift smaller than this reads as the same.
    static let same = 15.0
    /// The size linked with a larger waist in a review of 27 studies.
    static let large = 60.0

    /// Minutes the weekend's mean mid-sleep is later than the weekdays' (negative: earlier); nil
    /// with fewer than 4 weekend or 8 weekday nights.
    static func minutes(_ day: Day, history: ScoreHistory) -> Double? {
        let calendar = history.calendar
        var weekend: [Double] = []
        var weekdays: [Double] = []
        for offset in 0..<nights {
            let night = day.adding(days: -offset, calendar: calendar)
            guard let sleep = history[night]?.sleep else { continue }
            let noon = night.start(calendar: calendar).addingTimeInterval(-12 * 3_600)
            let middle = (sleep.start.timeIntervalSince(noon) + sleep.end.timeIntervalSince(noon)) / 2 / 60
            let weekday = calendar.component(.weekday, from: night.start(calendar: calendar))
            if weekday == 1 || weekday == 7 { weekend.append(middle) } else { weekdays.append(middle) }
        }
        guard weekend.count >= minimumWeekend, weekdays.count >= minimumWeekdays,
              let late = Statistics.mean(weekend), let usual = Statistics.mean(weekdays) else { return nil }
        return late - usual
    }
}
