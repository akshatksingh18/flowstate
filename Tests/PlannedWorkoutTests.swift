import HealthKit
import WorkoutKit
import XCTest
@testable import FlowState

final class PlannedWorkoutTests: XCTestCase {
    func testTestWorkoutIsAnOutdoorRunOfFiveTwentyFive() throws {
        let plan = PlannedWorkout.plan()
        let run = try XCTUnwrap(PlannedWorkout.custom(plan))
        XCTAssertEqual(run.displayName, "FlowState test")
        XCTAssertEqual(run.activity, .running)
        XCTAssertEqual(run.location, .outdoor)
        XCTAssertEqual(PlannedWorkout.minutes(try XCTUnwrap(run.warmup).goal), 5)
        XCTAssertEqual(run.blocks.count, 1)
        XCTAssertEqual(run.blocks.first?.iterations, 1)
        XCTAssertEqual(run.blocks.first?.steps.map(\.purpose), [.work])
        XCTAssertEqual(PlannedWorkout.minutes(try XCTUnwrap(run.blocks.first?.steps.first).step.goal), 20)
        XCTAssertEqual(PlannedWorkout.minutes(try XCTUnwrap(run.cooldown).goal), 5)
        XCTAssertEqual(PlannedWorkout.summary(plan), "Outdoor run: 5 + 20 + 5 min")
    }

    func testPlanKeepsTheGivenID() {
        let id = UUID()
        XCTAssertEqual(PlannedWorkout.plan(id: id).id, id)
    }

    func testTomorrowMorningIsSevenOClockTheNextDay() {
        let calendar = TestCalendar.utc
        let afternoon = PlannedWorkout.tomorrowMorning(after: TestCalendar.date(2026, 12, 9, 15, 30), calendar: calendar)
        XCTAssertEqual(afternoon, DateComponents(year: 2026, month: 12, day: 10, hour: 7, minute: 0))
        let lateNight = PlannedWorkout.tomorrowMorning(after: TestCalendar.date(2026, 12, 31, 23, 59), calendar: calendar)
        XCTAssertEqual(lateNight, DateComponents(year: 2027, month: 1, day: 1, hour: 7, minute: 0))
        let early = PlannedWorkout.tomorrowMorning(after: TestCalendar.date(2026, 12, 9, 0, 5), calendar: calendar)
        XCTAssertEqual(early, DateComponents(year: 2026, month: 12, day: 10, hour: 7, minute: 0))
    }

    func testFindsOnlyTheTestWorkoutsAmongTheScheduled() {
        let date = DateComponents(year: 2026, month: 12, day: 10, hour: 7, minute: 0)
        let ours = ScheduledWorkoutPlan(PlannedWorkout.plan(), date: date)
        let other = ScheduledWorkoutPlan(
            WorkoutPlan(.custom(CustomWorkout(activity: .running, location: .outdoor, displayName: "Easy run")), id: UUID()),
            date: date
        )
        XCTAssertEqual(PlannedWorkout.ours(in: [other, ours]), [ours])
        XCTAssertEqual(PlannedWorkout.ours(in: [other]), [])
    }

    func testMinutesReadsOnlyTimeGoals() {
        XCTAssertEqual(PlannedWorkout.minutes(.time(1, .hours)), 60)
        XCTAssertNil(PlannedWorkout.minutes(.distance(5, .kilometers)))
        XCTAssertNil(PlannedWorkout.minutes(.open))
    }
    @MainActor
    func testWeekPlanRunIsOneTimedBlockNamedForFlowState() throws {
        let run = try XCTUnwrap(PlannedWorkout.custom(WatchRuns.plan(minutes: 35, indoor: true)))
        XCTAssertEqual(run.displayName, WatchRuns.name)
        XCTAssertEqual(run.location, .indoor)
        XCTAssertEqual(run.activity, .running)
        XCTAssertNil(run.warmup)
        XCTAssertEqual(PlannedWorkout.minutes(try XCTUnwrap(run.blocks.first?.steps.first).step.goal), 35)
        let at = WatchRuns.components(Day(year: 2026, month: 12, day: 15), calendar: TestCalendar.utc)
        XCTAssertEqual([at.year, at.month, at.day, at.hour, at.minute], [2026, 12, 15, 7, 0])
    }
}
