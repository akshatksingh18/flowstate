import XCTest
@testable import FlowState

final class LogReminderTests: XCTestCase {
    private let calendar = TestCalendar.utc
    private let oats = Food(name: "Oats", unit: .gram, nutrientsPerBase: Nutrients(energy: 380), servingAmount: nil)

    private func breakfast(_ day: Int, _ hour: Int, _ minute: Int = 0) -> FoodEntry {
        FoodEntry(id: UUID(), day: Day(year: 2026, month: 11, day: day), slot: .breakfast, group: "", foodID: oats.id, name: "Oats",
                  amount: 60, unit: .gram, nutrients: Nutrients(energy: 228), eatenAt: TestCalendar.date(2026, 11, day, hour, minute),
                  loggedAt: TestCalendar.date(2026, 11, day, hour, minute), revision: 1, healthRevision: nil)
    }

    func testTheUsualTimeIsTheMiddleOfEachDaysFirst() {
        let dates = [TestCalendar.date(2026, 11, 25, 8), TestCalendar.date(2026, 11, 25, 10), TestCalendar.date(2026, 11, 26, 8, 30),
                     TestCalendar.date(2026, 11, 27, 9, 10)]
        XCTAssertEqual(LogReminderPlan.usualMinute(dates, calendar: calendar), 8 * 60 + 30)
        XCTAssertNil(LogReminderPlan.usualMinute(Array(dates.prefix(2)), calendar: calendar))
    }

    func testAUsualMealIsRemindedAfterItsTimeWhileUnlogged() {
        let entries = [breakfast(25, 8), breakfast(26, 8), breakfast(27, 8)]
        let early = LogReminderPlan.meals(entries, foods: [oats], now: TestCalendar.date(2026, 11, 28, 7), calendar: calendar)
        XCTAssertEqual(early.map(\.date), [TestCalendar.date(2026, 11, 28, 8, 45), TestCalendar.date(2026, 11, 29, 8, 45)])
        XCTAssertEqual(early.first?.kind, .meal(.breakfast))
        XCTAssertEqual(early.first?.title, "Usual breakfast?")
        XCTAssertEqual(early.first?.body, "Oats")

        // Logged today, or past its time: only tomorrow's.
        let logged = LogReminderPlan.meals(entries + [breakfast(28, 7)], foods: [oats], now: TestCalendar.date(2026, 11, 28, 7, 30),
                                           calendar: calendar)
        XCTAssertEqual(logged.map(\.date), [TestCalendar.date(2026, 11, 29, 8, 45)])
        let late = LogReminderPlan.meals(entries, foods: [oats], now: TestCalendar.date(2026, 11, 28, 9), calendar: calendar)
        XCTAssertEqual(late.map(\.date), [TestCalendar.date(2026, 11, 29, 8, 45)])

        // Without a habit there is nothing to log in one tap.
        XCTAssertEqual(LogReminderPlan.meals(Array(entries.prefix(2)), foods: [oats], now: TestCalendar.date(2026, 11, 28, 7),
                                             calendar: calendar), [])
    }

    func testTheWeighInIsRemindedOnDaysWithoutOne() {
        let weighIns = [TestCalendar.date(2026, 11, 25, 7), TestCalendar.date(2026, 11, 26, 7, 10), TestCalendar.date(2026, 11, 27, 6, 50)]
        let now = TestCalendar.date(2026, 11, 28, 6)
        XCTAssertEqual(LogReminderPlan.weight(weighIns, now: now, calendar: calendar).map(\.date),
                       [TestCalendar.date(2026, 11, 28, 7, 45), TestCalendar.date(2026, 11, 29, 7, 45)])
        XCTAssertEqual(LogReminderPlan.weight(weighIns + [TestCalendar.date(2026, 11, 28, 5, 30)], now: now, calendar: calendar).map(\.date),
                       [TestCalendar.date(2026, 11, 29, 7, 45)])
    }

    func testTheTypedWeightIsItsNumber() {
        XCTAssertEqual(LogReminderPlan.weight(from: "78,4 kg"), 78.4)
        XCTAssertEqual(LogReminderPlan.weight(from: " 172.5"), 172.5)
        XCTAssertNil(LogReminderPlan.weight(from: "heavy"))
        XCTAssertNil(LogReminderPlan.weight(from: "0"))
    }
}
