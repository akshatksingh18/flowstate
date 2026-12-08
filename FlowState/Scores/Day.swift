import Foundation

/// A calendar day in the phone's current calendar, the unit every daily summary and score is
/// keyed by. Stored as `yyyy-MM-dd` so keys sort and survive time-zone changes as text.
struct Day: Hashable, Comparable, Codable, CustomStringConvertible {
    let year: Int
    let month: Int
    let day: Int

    init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    init(_ date: Date, calendar: Calendar = .current) {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        self.init(year: parts.year ?? 0, month: parts.month ?? 0, day: parts.day ?? 0)
    }

    init?(key: String) {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        self.init(year: parts[0], month: parts[1], day: parts[2])
    }

    var key: String { String(format: "%04d-%02d-%02d", year, month, day) }
    var description: String { key }

    func start(calendar: Calendar = .current) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day)) ?? .distantPast
    }

    func adding(days: Int, calendar: Calendar = .current) -> Day {
        Day(calendar.date(byAdding: .day, value: days, to: start(calendar: calendar)) ?? .distantPast, calendar: calendar)
    }

    /// The interval a day's summary reads from Apple Health: from noon the day before (so the
    /// night that ends this morning is included) to the end of the day. Noon is the clock's, as in
    /// `affected(by:)`, also on a day the clocks change.
    func readWindow(calendar: Calendar = .current) -> DateInterval {
        let before = adding(days: -1, calendar: calendar).start(calendar: calendar)
        let start = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: before) ?? before.addingTimeInterval(12 * 3600)
        return DateInterval(start: start, end: adding(days: 1, calendar: calendar).start(calendar: calendar))
    }

    /// The latest day on or before this one that falls on `weekday` (1 Sunday ... 7 Saturday):
    /// the first day of its week.
    func weekStart(weekday: Int, calendar: Calendar = .current) -> Day {
        let current = calendar.component(.weekday, from: start(calendar: calendar))
        return adding(days: -((current - weekday + 7) % 7), calendar: calendar)
    }

    static func < (lhs: Day, rhs: Day) -> Bool { lhs.key < rhs.key }

    /// The days whose summary a sample can change: every day it touches, plus the next day when
    /// it ends after noon (that day's read window starts at noon the day before).
    static func affected(by interval: DateInterval, calendar: Calendar = .current) -> Set<Day> {
        var days: Set<Day> = []
        var day = Day(interval.start, calendar: calendar)
        let last = Day(interval.end, calendar: calendar)
        while day <= last {
            days.insert(day)
            day = day.adding(days: 1, calendar: calendar)
        }
        if calendar.component(.hour, from: interval.end) >= 12 {
            days.insert(last.adding(days: 1, calendar: calendar))
        }
        return days
    }
}
