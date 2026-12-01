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
}
