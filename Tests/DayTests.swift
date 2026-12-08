import XCTest
@testable import FlowState

final class DayTests: XCTestCase {
    private let calendar = TestCalendar.utc
    private func date(_ day: Int, _ hour: Int) -> Date { TestCalendar.date(2026, 11, day, hour) }

    func testKeyRoundTrips() {
        let day = Day(year: 2026, month: 3, day: 7)
        XCTAssertEqual(day.key, "2026-03-07")
        XCTAssertEqual(Day(key: "2026-03-07"), day)
        XCTAssertNil(Day(key: "2026-03"))
        XCTAssertNil(Day(key: "not a day"))
    }

    func testOrderingAndAddingAcrossMonths() {
        let end = Day(year: 2026, month: 11, day: 30)
        XCTAssertEqual(end.adding(days: 1, calendar: calendar), Day(year: 2026, month: 12, day: 1))
        XCTAssertEqual(Day(year: 2026, month: 12, day: 1).adding(days: -1, calendar: calendar), end)
        XCTAssertLessThan(end, Day(year: 2026, month: 12, day: 1))
    }

    func testWeekStartIsTheLatestChosenWeekday() {
        let saturday = Day(year: 2026, month: 11, day: 28)
        XCTAssertEqual(saturday.weekStart(weekday: 2, calendar: calendar), Day(year: 2026, month: 11, day: 23))
        XCTAssertEqual(saturday.weekStart(weekday: 1, calendar: calendar), Day(year: 2026, month: 11, day: 22))
        XCTAssertEqual(saturday.weekStart(weekday: 7, calendar: calendar), saturday)
        XCTAssertEqual(Day(year: 2026, month: 12, day: 1).weekStart(weekday: 2, calendar: calendar), Day(year: 2026, month: 11, day: 30))
    }

    func testReadWindowStartsAtNoonTheDayBefore() {
        let window = Day(year: 2026, month: 11, day: 28).readWindow(calendar: calendar)
        XCTAssertEqual(window.start, date(27, 12))
        XCTAssertEqual(window.end, date(29, 0))
    }

    func testMorningSampleAffectsTheDaysItTouches() {
        let night = DateInterval(start: date(27, 23), end: date(28, 7))
        XCTAssertEqual(Day.affected(by: night, calendar: calendar), [
            Day(year: 2026, month: 11, day: 27), Day(year: 2026, month: 11, day: 28),
        ])
    }

    func testAfternoonSampleAlsoAffectsTheNextDay() {
        let afternoon = DateInterval(start: date(28, 10), end: date(28, 13))
        XCTAssertEqual(Day.affected(by: afternoon, calendar: calendar), [
            Day(year: 2026, month: 11, day: 28), Day(year: 2026, month: 11, day: 29),
        ])
    }

    /// The quarter-hour shortcut gives the same days as asking the calendar for every sample.
    func testManySamplesAffectTheSameDaysAsOneByOne() throws {
        for zone in ["UTC", "Asia/Kathmandu", "America/New_York", "Australia/Lord_Howe"] {
            var calendar = TestCalendar.utc
            calendar.timeZone = try XCTUnwrap(TimeZone(identifier: zone))
            // Both 2026 clock changes fall inside the two stretches.
            for start in [TestCalendar.date(2026, 10, 2), TestCalendar.date(2026, 10, 30)] {
                var affected = AffectedDays(calendar: calendar)
                var expected: Set<Day> = []
                for index in 0..<1_500 {
                    let begin = start.addingTimeInterval(Double(index) * 173)
                    let end = begin.addingTimeInterval(index.isMultiple(of: 50) ? 5_400 : 0)
                    affected.insert(start: begin, end: end)
                    expected.formUnion(Day.affected(by: DateInterval(start: begin, end: end), calendar: calendar))
                }
                XCTAssertEqual(affected.days, expected, zone)
            }
        }
    }

    func testReadWindowSlicesCoverItOnce() {
        let window = Day(year: 2026, month: 11, day: 28).readWindow(calendar: calendar)
        let slices = HealthSamples.slices(window, length: 6 * 3600)
        XCTAssertEqual(slices.count, 6)
        XCTAssertEqual(slices.first?.start, window.start)
        XCTAssertEqual(slices.last?.end, window.end)
        for (previous, next) in zip(slices, slices.dropFirst()) { XCTAssertEqual(previous.end, next.start) }
        XCTAssertEqual(HealthSamples.slices(window, length: 30 * 3600).map(\.duration), [30 * 3600, 6 * 3600])
    }

    /// Every zone steps one calendar day at a time, also where the clocks change at midnight
    /// (Santiago) or by half an hour (Lord Howe), so a trip never skips or repeats a day.
    func testDaysStepOneAtATimeInEveryZone() throws {
        for zone in ["America/Santiago", "Asia/Kathmandu", "America/New_York", "Australia/Lord_Howe", "Pacific/Apia", "Asia/Tokyo"] {
            var calendar = TestCalendar.utc
            calendar.timeZone = try XCTUnwrap(TimeZone(identifier: zone))
            var day = Day(year: 2026, month: 1, day: 1)
            var expected = TestCalendar.date(2026, 1, 1)
            for _ in 0..<800 {
                let next = day.adding(days: 1, calendar: calendar)
                expected = try XCTUnwrap(TestCalendar.utc.date(byAdding: .day, value: 1, to: expected))
                XCTAssertEqual(next, Day(expected, calendar: TestCalendar.utc), zone)
                XCTAssertEqual(Day(next.start(calendar: calendar), calendar: calendar), next, zone)
                day = next
            }
        }
    }

    /// The read window starts at the clock's noon, as `affected(by:)` counts it, on the days the
    /// clocks go back and forward.
    func testTheReadWindowStartsAtTheClocksNoonWhenTheyChange() throws {
        var newYork = TestCalendar.utc
        newYork.timeZone = try XCTUnwrap(TimeZone(identifier: "America/New_York"))
        for (month, day) in [(3, 8), (11, 1)] {
            let window = Day(year: 2026, month: month, day: day + 1).readWindow(calendar: newYork)
            XCTAssertEqual(window.start, newYork.date(from: DateComponents(year: 2026, month: month, day: day, hour: 12)))
            let lateMorning = try XCTUnwrap(newYork.date(from: DateComponents(year: 2026, month: month, day: day, hour: 11, minute: 30)))
            XCTAssertFalse(window.contains(lateMorning))
            XCTAssertFalse(Day.affected(by: DateInterval(start: lateMorning, duration: 0), calendar: newYork)
                .contains(Day(year: 2026, month: month, day: day + 1)))
        }
    }
}
