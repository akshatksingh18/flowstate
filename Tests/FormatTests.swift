import XCTest
@testable import FlowState

final class FormatTests: XCTestCase {
    private let posix = Locale(identifier: "en_US_POSIX")

    func testDurations() {
        XCTAssertEqual(Format.hoursMinutes(7 * 3_600 + 43 * 60), "7h 43m")
        XCTAssertEqual(Format.hoursMinutes(-60), "0h 00m")
        XCTAssertEqual(Format.signedDuration(33 * 60), "+33m")
        XCTAssertEqual(Format.signedDuration(-12 * 60), "\u{2212}12m")
        XCTAssertEqual(Format.signedDuration(65 * 60), "+1h 05m")
        XCTAssertEqual(Format.signedDuration(0), "0m")
    }

    func testSparseAxisLabelsKeepTheEndsClear() {
        XCTAssertEqual(sparseIndices(0, every: 7), [])
        XCTAssertEqual(sparseIndices(1, every: 7), [0])
        XCTAssertEqual(sparseIndices(7, every: 1), [0, 1, 2, 3, 4, 5, 6])
        XCTAssertEqual(sparseIndices(30, every: 7), [0, 7, 14, 21, 29])
        XCTAssertEqual(sparseIndices(12, every: 3), [0, 3, 6, 9, 11])
    }

    func testNumbers() {
        XCTAssertEqual(Format.number(11.64, digits: 1, locale: posix), "11.6")
        XCTAssertEqual(Format.signed(-2, locale: posix), "\u{2212}2")
        XCTAssertEqual(Format.signed(0.3, digits: 1, locale: posix), "+0.3")
        XCTAssertEqual(Format.signed(-0.04, digits: 1, locale: posix), "0.0")
    }

    func testClocks() {
        XCTAssertEqual(Format.clock(TestCalendar.date(2026, 11, 27, 23, 42), calendar: TestCalendar.utc), "23:42")
        XCTAssertEqual(Format.clock(minutesAfterNoon: 678), "23:18")
        XCTAssertEqual(Format.clock(minutesAfterNoon: 780), "01:00")
        XCTAssertEqual(Format.clock(minutesAfterNoon: -30), "11:30")
        XCTAssertEqual(Format.elapsed(28 * 60 + 40), "28:40")
        XCTAssertEqual(Format.elapsed(3_725), "1:02:05")
        XCTAssertEqual(Format.pace(seconds: 1_655, metres: 5_000), "5:31")
        XCTAssertNil(Format.pace(seconds: 600, metres: 0))
    }

    func testActivityNames() {
        XCTAssertEqual(Format.activity(37), "Run")
        XCTAssertEqual(Format.activity(50), "Strength")
        XCTAssertEqual(Format.activity(9_999), "Workout")
    }

    func testOrdinalsAndWeekdays() {
        XCTAssertEqual([1, 2, 3, 4, 11, 12, 13, 21, 22, 103, 111].map(Format.ordinal),
                       ["1st", "2nd", "3rd", "4th", "11th", "12th", "13th", "21st", "22nd", "103rd", "111th"])
        let saturday = Day(year: 2026, month: 11, day: 28)
        XCTAssertEqual(Format.weekday(saturday, calendar: TestCalendar.utc, locale: posix), "Sat")
        XCTAssertEqual(Format.weekday(saturday, wide: true, calendar: TestCalendar.utc, locale: posix), "Saturday")
    }
}
