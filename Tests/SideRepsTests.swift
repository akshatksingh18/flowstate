import SwiftData
import XCTest
@testable import FlowState

/// Reps logged for each side on their own.
final class SideRepsTests: XCTestCase {
    private let start = TestCalendar.date(2026, 11, 28, 18)
    private let us = Locale(identifier: "en_US")

    func testNamesDoneOneSideAtATime() {
        for name in ["Single-arm row", "One arm press", "Single leg curl", "Bulgarian split squat", "Side plank"] {
            XCTAssertTrue(SideReps.guess(name), name)
        }
        for name in ["Bench press", "Lateral raise", "Squat", "Plank"] { XCTAssertFalse(SideReps.guess(name), name) }
    }

    func testTypedRepsNeedBothSides() {
        XCTAssertEqual(SideReps.typed(" 8 ", right: nil)?.reps, 8)
        XCTAssertNil(SideReps.typed("8", right: nil)?.sides)
        XCTAssertEqual(SideReps.typed("8", right: "7")?.reps, 7)
        XCTAssertEqual(SideReps.typed("8", right: "7")?.sides, SideReps(left: 8, right: 7))
        for (left, right) in [("8", ""), ("8", "0"), ("0", "8"), ("x", "8")] { XCTAssertNil(SideReps.typed(left, right: right)) }
    }

    func testASetCountsTheSideWithFewer() throws {
        var workout = LiftWorkout(startedAt: start)
        let id = try workout.addExercise("Single-arm row", loadMode: .perHand, unit: .kg, perSide: true)
        let set = try workout.addSet(to: id, reps: 10, load: 20, at: start, sides: SideReps(left: 10, right: 8))
        XCTAssertEqual(set.reps, 8)
        XCTAssertEqual(LiftText.set(set, mode: .perHand, locale: us), "20 × 10/8")
        XCTAssertThrowsError(try workout.addSet(to: id, reps: 10, load: 20, at: start, sides: SideReps(left: 10, right: 0)))

        try workout.updateSet(set.id, in: id, reps: 9, load: 20, sides: SideReps(left: 9, right: 9))
        XCTAssertEqual(workout.exercises[0].sets[0].sides, SideReps(left: 9, right: 9))
        try workout.updateSet(set.id, in: id, reps: 9, load: 20)
        XCTAssertNil(workout.exercises[0].sets[0].sides)

        _ = try LiftPlan.logSetsLeft(&workout, exerciseID: id, count: 2, reps: 8, load: 20, sides: SideReps(left: 8, right: 7), at: start)
        XCTAssertEqual(workout.exercises[0].sets.map(\.reps), [9, 7, 7])
    }

    func testTheChoiceFollowsTheExercise() throws {
        let choice = LiftSplit.Exercise(name: "Single-leg press", loadMode: .stack, perSide: true)
        let split = LiftSplit(name: "Legs", exercises: [choice, .init(name: "Squat", loadMode: .total)])
        var workout = LiftWorkout(split: split, startedAt: start)
        XCTAssertEqual(workout.exercises.map(\.perSide), [true, nil])
        try workout.swap(workout.exercises[1].id, for: choice)
        XCTAssertEqual(workout.exercises[1].perSide, true)
        try workout.setPerSide(false, for: workout.exercises[1].id)
        XCTAssertEqual(workout.exercises[1].perSide, false)
        XCTAssertEqual(LiftPlan.doneBefore([], splits: [split]).first { $0.name == "Single-leg press" }?.perSide, true)
    }

    /// Sessions saved before sides existed still read, and new ones keep both numbers.
    func testOlderSetsReadWithoutSides() throws {
        let old = #"{"id":"6F6C1E0A-0000-4000-8000-000000000002","reps":8,"load":20,"completedAt":0}"#
        XCTAssertNil(try JSONDecoder().decode(LiftSet.self, from: Data(old.utf8)).sides)
        let set = LiftSet(reps: 0, load: 20, completedAt: start, sides: SideReps(left: 8, right: 7))
        XCTAssertEqual(try JSONDecoder().decode(LiftSet.self, from: JSONEncoder().encode(set)), set)
        XCTAssertEqual(set.reps, 7)
    }
}
