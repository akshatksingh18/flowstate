import XCTest
@testable import FlowState

final class FoodWeekTests: XCTestCase {
    private let calendar = TestCalendar.utc
    private let locale = Locale(identifier: "en_US")
    private func day(_ month: Int, _ day: Int) -> Day { Day(year: 2026, month: month, day: day) }

    func testTheWeekRunsFromItsFirstDay() {
        // Wednesday Dec 16 2026, weeks from Monday.
        let week = FoodWeek.make(containing: day(12, 16), weekday: 2, calendar: calendar, locale: locale)
        XCTAssertEqual(week.days.first, day(12, 14))
        XCTAssertEqual(week.days.last, day(12, 20))
        XCTAssertEqual(week.letters, ["M", "T", "W", "T", "F", "S", "S"])
        XCTAssertEqual(week.title, "December 2026")
        let across = FoodWeek.make(containing: day(12, 1), weekday: 2, calendar: calendar, locale: locale)
        XCTAssertEqual(across.days.first, day(11, 30), "a week can start in the month before")
    }

    func testMarks() {
        let foodDays: Set<Day> = [day(12, 14), day(12, 16)]
        XCTAssertEqual(FoodWeek.mark(day(12, 14), foodDays: foodDays, today: day(12, 16)), .logged)
        XCTAssertEqual(FoodWeek.mark(day(12, 15), foodDays: foodDays, today: day(12, 16)), .empty)
        XCTAssertEqual(FoodWeek.mark(day(12, 17), foodDays: foodDays, today: day(12, 16)), .future)
        XCTAssertEqual(FoodWeek.mark(day(12, 16), foodDays: [], today: day(12, 16)), .empty, "today without food reads empty")
    }

    func testMonthCount() {
        let grid = MonthGrid.make(containing: day(12, 3), weekday: 2, calendar: calendar, locale: locale)
        XCTAssertEqual(FoodWeek.monthCount(grid, foodDays: [day(12, 1), day(12, 3), day(11, 30)], today: day(12, 3)),
                       "2 of 3 days with food")
        XCTAssertNil(FoodWeek.monthCount(grid, foodDays: [], today: day(11, 20)))
    }
}
