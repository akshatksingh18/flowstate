import XCTest
@testable import FlowState

/// Timed exercises: a set's reps are its seconds.
final class TimedHoldTests: XCTestCase {
    private let start = TestCalendar.date(2026, 11, 28, 18)
    private let us = Locale(identifier: "en_US")

    private func set(_ seconds: Int, _ load: Double = 0) -> LiftSet { LiftSet(reps: seconds, load: load, completedAt: start) }

    private func plank(_ sets: [LiftSet], range: RepRange? = .timedUsual) -> LiftExercise {
        LiftExercise(name: "Plank", loadMode: .timed, unit: .kg, sets: sets, repRange: range)
    }

    func testSetsReadAsSeconds() {
        XCTAssertEqual(LiftText.set(set(45), mode: .timed, locale: us), "45 s")
        XCTAssertEqual(LiftText.set(set(45, 20), mode: .timed, locale: us), "20 × 45 s")
    }

    func testNoMaxIsEstimatedFromSeconds() {
        XCTAssertNil(LiftProgress.setScore(set(8, 20), mode: .timed))
        XCTAssertNotNil(LiftProgress.setScore(set(8, 20)))
        XCTAssertNil(LiftPlan.warmUpLoad(20, share: 0.5, plank([])))
        let days = (0..<6).map { day -> LiftWorkout in
            let date = start.addingTimeInterval(Double(day - 40) * 86_400)
            return LiftWorkout(startedAt: date, endedAt: date.addingTimeInterval(600), exercises: [plank([set(8, 20 + Double(day))])])
        }
        XCTAssertTrue(StrengthTrend.compute(days.reversed(), now: start).isEmpty)
    }

    func testALongerHoldIsBetter() {
        XCTAssertEqual(LiftProgress.compare(set(50), with: set(45), mode: .timed), .better)
        XCTAssertEqual(LiftProgress.bestSet([set(30), set(50), set(40)], mode: .timed)?.reps, 50)
    }

    func testStepsAndSuggestionsMoveByFiveSeconds() {
        XCTAssertEqual(LiftPlan.stepped(reps: 45, up: true, mode: .timed), 50)
        XCTAssertEqual(LiftPlan.stepped(reps: 3, up: false, mode: .timed), 1)
        let next = LiftPlan.suggestion(plank([]), last: plank([set(45)]), range: .timedUsual, planned: 3)
        XCTAssertEqual(next?.reps, 50)
        XCTAssertEqual(next?.load, 0)
        XCTAssertEqual(LiftText.oneMore(last: set(45), offered: 50, mode: .timed), "45 seconds last time; 5 more today.")
    }

    func testAHoldWithoutWeightNeverAsksForMoreWeight() {
        let full = Array(repeating: set(60), count: 3)
        XCTAssertEqual(RepRange.timedUsual.aim(today: full, last: [], planned: 3, unit: .kg, mode: .timed), .reach(next: nil))
        let held = Array(repeating: set(60, 20), count: 3)
        XCTAssertEqual(RepRange.timedUsual.aim(today: held, last: [], planned: 3, unit: .kg, mode: .timed), .goUp(next: 22.5, today: true))
    }

    func testChangingTheLoadTypeChangesTheAim() {
        XCTAssertEqual(RepRange.kept(.usual, from: .total, to: .timed), .timedUsual)
        XCTAssertEqual(RepRange.kept(.timedUsual, from: .timed, to: .perHand), .usual)
        XCTAssertEqual(RepRange.kept(RepRange(low: 5, high: 8), from: .total, to: .perHand), RepRange(low: 5, high: 8))
        XCTAssertNil(RepRange.kept(nil, from: .total, to: .timed))
        XCTAssertTrue(RepRange.timedChoices.contains(.timedUsual))
    }
}
