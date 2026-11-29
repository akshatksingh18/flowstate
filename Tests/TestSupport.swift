import Foundation
@testable import FlowState

/// A fixed UTC Gregorian calendar, so tests never depend on the simulator's time zone.
enum TestCalendar {
    static let utc: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    static func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 0, _ minute: Int = 0) -> Date {
        utc.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
    }
}

/// Beats whose successive intervals are `intervals` (seconds); `gaps` marks beat indexes the Watch
/// flagged as preceded by a gap.
func beats(_ intervals: [Double], gaps: Set<Int> = []) -> [HeartRateVariability.Beat] {
    var time = 0.0
    var result = [HeartRateVariability.Beat(time: 0, precededByGap: false)]
    for (offset, interval) in intervals.enumerated() {
        time += interval
        result.append(.init(time: time, precededByGap: gaps.contains(offset + 1)))
    }
    return result
}

func alternating(_ first: Double, _ second: Double, count: Int) -> [Double] {
    (0..<count).map { $0.isMultiple(of: 2) ? first : second }
}
