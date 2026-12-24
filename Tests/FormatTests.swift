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
        XCTAssertEqual(Format.number(-0.04, digits: 1, locale: posix), "0.0")
        XCTAssertEqual(Format.number(-0.4, locale: posix), "0")
        XCTAssertEqual(Format.number(-0.6, locale: posix), "-1")
    }

    func testDateRangeShowsYearsOnlyWhenTheyDiffer() {
        let end = Day(year: 2026, month: 12, day: 24)
        XCTAssertEqual(Format.dateRange(Day(year: 2026, month: 11, day: 25), end, calendar: TestCalendar.utc, locale: posix), "Nov 25 – Dec 24")
        XCTAssertEqual(Format.dateRange(Day(year: 2025, month: 12, day: 25), end, calendar: TestCalendar.utc, locale: Locale(identifier: "en_US")),
                       "Dec 25, 2025 – Dec 24, 2026")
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

    func testDistancePaceAndEnergyInEachUnit() {
        let metric = Units(), other = Units(distance: .mi, energy: .kJ)
        XCTAssertEqual(Format.pace(seconds: 1_655, metres: 5_000, units: other), "8:53")
        XCTAssertEqual(metric.distanceText(5_020, digits: 2, locale: posix), "5.02")
        XCTAssertEqual(other.distanceText(5_020, digits: 2, locale: posix), "3.12")
        XCTAssertEqual(metric.energyText(850, locale: posix), "850")
        XCTAssertEqual(other.energyText(100, locale: posix), "418")
        XCTAssertEqual(metric.signedEnergy(-750, locale: posix), "\u{2212}750")
        XCTAssertEqual(other.signedEnergy(100, locale: posix), "+418")
        XCTAssertEqual([metric.distanceName, metric.energyName, other.distanceName, other.energyName], ["km", "kcal", "mi", "kJ"])
        XCTAssertEqual(metric.energyPerKilogram, "7,700 kcal per kg")
        XCTAssertEqual(other.energyPerKilogram, "32,200 kJ per kg")
        XCTAssertEqual(metric.energyPerGram, "4, 4 and 9 kcal per gram")
        XCTAssertEqual(other.energyPerGram, "16.7, 16.7 and 37.7 kJ per gram")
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

    func testStampsNameTheDayAndTheTime() {
        let now = TestCalendar.date(2026, 12, 23, 20)
        func stamp(_ date: Date) -> String { Format.stamp(date, now: now, calendar: TestCalendar.utc, locale: Locale(identifier: "en_US")) }
        XCTAssertEqual(stamp(TestCalendar.date(2026, 12, 23, 18, 22)), "Today at 18:22")
        XCTAssertEqual(stamp(TestCalendar.date(2026, 12, 16, 9, 5)), "Wed, Dec 16 at 09:05")
        XCTAssertEqual(stamp(TestCalendar.date(2025, 12, 16, 9, 5)), "Tue, Dec 16, 2025 at 09:05")
    }

    func testShortDurationsLeaveOutAZeroPart() {
        XCTAssertEqual(Format.shortDuration(8 * 3_600), "8h")
        XCTAssertEqual(Format.shortDuration(4_320), "1h 12m")
        XCTAssertEqual(Format.shortDuration(1_800), "30m")
    }

    func testCountedNumbersWriteLikeTheOriginal() throws {
        XCTAssertEqual(try XCTUnwrap(CountedNumber("6,052")).text(at: 0.5), "3,026")
        XCTAssertEqual(try XCTUnwrap(CountedNumber("9.6")).text(at: 0.5), "4.8")
        XCTAssertEqual(try XCTUnwrap(CountedNumber("−2")).text(at: 0.5), "−1")
        XCTAssertEqual(try XCTUnwrap(CountedNumber("72")).text(at: 0), "0")
        XCTAssertEqual(try XCTUnwrap(CountedNumber("6,052")).text(at: 1), "6,052")
        for text in ["—", "3/14", "7h 24m", "1.2.3", "", ".5"] {
            XCTAssertNil(CountedNumber(text), text)
        }
    }
}
