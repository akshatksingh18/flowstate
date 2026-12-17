import XCTest
@testable import FlowState

final class CalorieBankTests: XCTestCase {
    private let calendar = TestCalendar.utc
    private let monday = Day(year: 2026, month: 11, day: 23)

    private func day(_ offset: Int) -> Day { monday.adding(days: offset, calendar: calendar) }

    private func bank(
        today offset: Int, eaten: [Int: Double], maintenance: [Int: Double] = [:], goalFrom: Int = 0,
        bmr: Double? = nil, spread: CalorieBank.Spread = .even
    ) -> CalorieBank? {
        let start = day(goalFrom)
        return CalorieBank.make(
            today: day(offset), weekday: 2, goal: { $0 >= start ? 2_300 : nil },
            eaten: Dictionary(uniqueKeysWithValues: eaten.map { (day($0.key), $0.value) }),
            maintenance: Dictionary(uniqueKeysWithValues: maintenance.map { (day($0.key), $0.value) }),
            bmr: bmr, spread: spread, calendar: calendar
        )
    }

    func testLastDayOfTheWeekGetsTheWholeBank() throws {
        let eaten: [Int: Double] = [0: 2_050, 1: 2_180, 2: 1_920, 3: 2_610, 4: 2_240, 5: 2_050, 6: 1_441]
        let estimates: [Int: Double] = [0: 2_390, 1: 2_455, 2: 2_310, 3: 2_520, 4: 2_405, 5: 2_560]
        let week = try XCTUnwrap(bank(today: 6, eaten: eaten, maintenance: estimates))
        XCTAssertEqual(week.weekStart, monday)
        XCTAssertEqual(week.budget, 16_100)
        XCTAssertEqual(week.eaten, 14_491)
        XCTAssertEqual(week.banked, 750)
        XCTAssertEqual(week.daysLeft, 1)
        XCTAssertEqual(week.todayAllowance, 3_050)
        XCTAssertEqual(week.weekLeft, 1_609)
        XCTAssertEqual(week.maintenanceGap, -1_590)
        XCTAssertEqual(try XCTUnwrap(week.gapKilograms), -1_590 / 7_700, accuracy: 1e-12)
        XCTAssertEqual(week.finished.count, 6)
    }

    func testUnloggedDaysNeitherBankNorSpend() throws {
        let week = try XCTUnwrap(bank(today: 2, eaten: [1: 2_000]))
        XCTAssertEqual(week.banked, 300)
        XCTAssertEqual(week.daysLeft, 5)
        XCTAssertEqual(week.todayAllowance, 2_360)
        XCTAssertEqual(week.weekLeft, 5 * 2_300 + 300)
        XCTAssertEqual(week.budget, 7 * 2_300)
        XCTAssertNil(week.maintenanceGap)
        XCTAssertEqual(try XCTUnwrap(bank(today: 2, eaten: [1: 2_000], spread: .whole)).todayAllowance, 2_600)
    }

    func testAllowanceNeverDropsBelowBMR() throws {
        let week = try XCTUnwrap(bank(today: 2, eaten: [1: 4_000], bmr: 2_000))
        XCTAssertEqual(week.banked, -1_700)
        XCTAssertEqual(week.todayAllowance, 2_000)
        XCTAssertEqual(try XCTUnwrap(bank(today: 2, eaten: [1: 4_000])).todayAllowance, 1_960)
    }

    /// A goal under BMR isn't raised to it, and going over stops at the goal.
    func testAGoalUnderBMRStaysTheFloor() throws {
        XCTAssertEqual(try XCTUnwrap(bank(today: 2, eaten: [:], bmr: 2_500)).todayAllowance, 2_300)
        XCTAssertEqual(try XCTUnwrap(bank(today: 2, eaten: [1: 4_000], bmr: 2_500)).todayAllowance, 2_300)
        XCTAssertEqual(try XCTUnwrap(bank(today: 2, eaten: [1: 2_000], bmr: 2_500)).todayAllowance, 2_360)
    }

    func testDaysBeforeTheFirstGoalAreLeftOut() throws {
        let week = try XCTUnwrap(bank(today: 2, eaten: [0: 1_000, 1: 2_000], goalFrom: 1))
        XCTAssertEqual(week.days.map(\.day), [day(1), day(2)])
        XCTAssertEqual(week.banked, 300)
        XCTAssertEqual(week.budget, 6 * 2_300)
        XCTAssertNil(bank(today: 2, eaten: [:], goalFrom: 3))
    }
}
