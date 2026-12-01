import Foundation

/// Collects the days many samples can change. Two samples lying inside the same quarter hour change
/// the same days, so only the first one needs the calendar: a first sync reads hundreds of thousands.
/// Every time zone's hours and clock changes fall on quarter hours.
struct AffectedDays {
    private(set) var days: Set<Day> = []
    private var seen: Set<Int> = []
    private let calendar: Calendar

    init(calendar: Calendar = .current) {
        self.calendar = calendar
    }

    mutating func insert(start: Date, end: Date) {
        let end = max(start, end)
        let quarter = Self.quarter(start)
        let isShort = quarter == Self.quarter(end)
        if isShort, seen.contains(quarter) { return }
        days.formUnion(Day.affected(by: DateInterval(start: start, end: end), calendar: calendar))
        if isShort { seen.insert(quarter) }
    }

    private static func quarter(_ date: Date) -> Int {
        Int((date.timeIntervalSinceReferenceDate / 900).rounded(.down))
    }
}
