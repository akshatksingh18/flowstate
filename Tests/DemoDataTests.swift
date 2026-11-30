import SwiftData
import XCTest
@testable import FlowState

/// The demo launch seeds every page with enough synthetic data to score and chart, and stays off
/// unless the launch argument asks for it.
@MainActor
final class DemoDataTests: XCTestCase {
    private let calendar = TestCalendar.utc
    private let now = TestCalendar.date(2026, 11, 29, 15)
    private var today: Day { Day(now, calendar: calendar) }

    func testOffWithoutTheLaunchArgument() {
        XCTAssertFalse(DemoMode.isOn)
        XCTAssertNil(DemoMode.tab)
        XCTAssertFalse(DemoMode.opensLifts)
    }

    func testSeedScoresEveryDayAndStopsAtNow() throws {
        let container = try DemoData.makeContainer(today: today, now: now, calendar: calendar)
        let days = try SummaryStore(context: container.mainContext).recent(limit: ScoreHistory.span)
        XCTAssertEqual(days.count, DemoData.days)
        let history = ScoreHistory(days, calendar: calendar)
        XCTAssertNotNil(Recovery.compute(today, history: history).value)
        XCTAssertNotNil(Strain.compute(today.adding(days: -1, calendar: calendar), history: history, profile: DemoMode.profile).value)

        let todays = try XCTUnwrap(days.first)
        XCTAssertEqual(todays.day, today)
        XCTAssertTrue(todays.wakingHeartRate.allSatisfy { $0.minute < 15 * 60 })
        // A run would make Workouts read its route from Health, which a demo launch never does.
        XCTAssertFalse(days.flatMap(\.workouts).contains(where: \.isRun))
        XCTAssertFalse(days.flatMap(\.workouts).isEmpty)
    }

    func testSeedFillsFoodBodyAndLifts() throws {
        let container = try DemoData.makeContainer(today: today, now: now, calendar: calendar)
        let context = container.mainContext
        let food = FoodLog(context: context, calendar: calendar)
        XCTAssertEqual(try food.entries(on: today).count, 4)
        XCTAssertEqual(try food.entries(on: today.adding(days: -1, calendar: calendar)).count, 8)
        XCTAssertEqual(try food.goal(on: today)?.targets.energy, 2_300)

        let body = BodyLog(context: context, calendar: calendar)
        XCTAssertEqual(try body.readings().count, 45)
        XCTAssertEqual(try body.measurements().count, 3)
        XCTAssertEqual(try body.phases().first?.phase, .cut)

        let lifts = LiftLog(context: context)
        XCTAssertEqual(try lifts.splits().map(\.name).sorted(), ["Pull", "Push"])
        let sessions = try lifts.finished()
        XCTAssertEqual(sessions.count, 14)
        XCTAssertTrue(sessions.allSatisfy { $0.setCount == 12 && $0.endedAt.map { $0 < now } == true })
        XCTAssertNil(try lifts.active())
    }
}
