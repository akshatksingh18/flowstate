import SwiftData
import XCTest
@testable import FlowState

/// Correcting a finished session and logging a past one.
final class SessionEditTests: XCTestCase {
    private let start = TestCalendar.date(2026, 11, 28, 18)

    private func at(_ minutes: Double) -> Date { start.addingTimeInterval(minutes * 60) }

    /// An hour: bench at 10 and 20 minutes, rows at 40.
    private func session() -> LiftWorkout {
        LiftWorkout(startedAt: start, endedAt: at(60), exercises: [
            LiftExercise(name: "Bench press", loadMode: .total, sets: [
                LiftSet(reps: 8, load: 60, completedAt: at(10)), LiftSet(reps: 8, load: 60, completedAt: at(20)),
            ]),
            LiftExercise(name: "Row", loadMode: .total, sets: [LiftSet(reps: 8, load: 50, completedAt: at(40))]),
        ])
    }

    func testMovingASessionMovesItsSets() {
        var workout = session()
        workout.reschedule(startedAt: at(-1_440), length: 3_600)
        XCTAssertEqual(workout.startedAt, at(-1_440))
        XCTAssertEqual(workout.endedAt, at(-1_380))
        XCTAssertEqual(workout.exercises.flatMap(\.sets).map(\.completedAt), [at(-1_430), at(-1_420), at(-1_400)])
    }

    func testAShorterSessionSqueezesItsSetsInside() {
        var workout = session()
        workout.reschedule(startedAt: start, length: 20 * 60)
        XCTAssertEqual(workout.exercises.flatMap(\.sets).map { $0.completedAt.timeIntervalSince(start) / 60 }, [5, 10, 20])
        workout.reschedule(startedAt: start, length: 30 * 60)
        XCTAssertEqual(workout.exercises[1].sets[0].completedAt, at(20), "a longer one leaves them")
    }

    func testAMissedSetSitsBetweenItsNeighbours() throws {
        var workout = session()
        let set = try workout.insertSet(in: workout.exercises[0].id, reps: 6, load: 60)
        XCTAssertEqual(set.completedAt, at(30))
        XCTAssertEqual(workout.exercises[0].sets.count, 3)
        XCTAssertEqual(try workout.insertSet(in: workout.exercises[1].id, reps: 6, load: 50).completedAt, at(50))
        XCTAssertThrowsError(try workout.insertSet(in: UUID(), reps: 6, load: 50))
        XCTAssertThrowsError(try workout.insertSet(in: workout.exercises[0].id, reps: 0, load: 50))
    }

    func testCheckingDropsEmptyExercisesAndRefusesTheRest() throws {
        var workout = session()
        try workout.insertExercise(LiftSplit.Exercise(name: "Plank", loadMode: .timed))
        XCTAssertEqual(try workout.checked(now: at(60)).exercises.map(\.name), ["Bench press", "Row"])
        XCTAssertThrowsError(try workout.checked(now: at(59))) { XCTAssertEqual($0 as? LiftWorkout.EditProblem, .inFuture) }
        var flat = workout
        flat.endedAt = start
        XCTAssertThrowsError(try flat.checked(now: at(60))) { XCTAssertEqual($0 as? LiftWorkout.EditProblem, .noLength) }
        for exercise in workout.exercises { workout.dropExercise(exercise.id) }
        XCTAssertThrowsError(try workout.checked(now: at(60))) { XCTAssertEqual($0 as? LiftWorkout.EditProblem, .noSets) }
    }

    func testDroppingTheLastSetKeepsTheExerciseWhileEditing() {
        var workout = session()
        workout.dropSet(workout.exercises[1].sets[0].id, from: workout.exercises[1].id)
        XCTAssertEqual(workout.exercises.count, 2)
        XCTAssertTrue(workout.exercises[1].sets.isEmpty)
    }

    func testAPastSessionTakesTheSplitAndSpreadsItsSets() throws {
        let split = LiftSplit(name: "Push", exercises: [LiftSplit.Exercise(name: "Bench press", loadMode: .total)])
        var past = LiftWorkout.past(split: split, startedAt: start, minutes: 40)
        XCTAssertFalse(past.isActive)
        XCTAssertEqual(past.splitName, "Push")
        XCTAssertEqual(past.exercises.map(\.name), ["Bench press"])
        for _ in 0..<3 { try past.insertSet(in: past.exercises[0].id, reps: 8, load: 60) }
        past.spreadSets()
        XCTAssertEqual(past.exercises[0].sets.map(\.completedAt), [at(10), at(20), at(30)])
        XCTAssertTrue(LiftWorkout.past(split: nil, startedAt: start, minutes: 40).exercises.isEmpty)
    }

    @MainActor
    func testARedatedSessionTakesItsNewPlaceInTheLog() throws {
        let container = try Persistence.makeContainer(inMemory: true)
        let log = LiftLog(context: ModelContext(container))
        var older = session()
        var newer = session()
        newer = LiftWorkout(startedAt: at(100), endedAt: at(160), exercises: newer.exercises)
        try log.save(older)
        try log.save(newer)
        XCTAssertEqual(try log.finished().map(\.id), [newer.id, older.id])
        older.reschedule(startedAt: at(200), length: 3_600)
        try log.save(older)
        XCTAssertEqual(try log.finished().map(\.id), [older.id, newer.id])
    }

    @MainActor
    func testAnEmptyLoadIsZeroOnlyWhereASetOftenHasNone() {
        let us = Locale(identifier: "en_US")
        XCTAssertEqual(LiftText.typedLoad("", mode: .timed, locale: us), 0)
        XCTAssertEqual(LiftText.typedLoad(" ", mode: .addedWeight, locale: us), 0)
        XCTAssertNil(LiftText.typedLoad("", mode: .total, locale: us))
        XCTAssertEqual(LiftText.typedLoad("7.5", mode: .timed, locale: us), 7.5)
        XCTAssertNil(LiftText.typedLoad("heavy", mode: .timed, locale: us))
    }

    func testASetNamesItsUnitOnlyWithALoad() {
        let us = Locale(identifier: "en_US")
        let hold = LiftSet(reps: 50, load: 0, completedAt: start)
        XCTAssertEqual(LiftText.setWithUnit(hold, mode: .timed, unit: .kg, locale: us), "50 s")
        XCTAssertEqual(LiftText.setWithUnit(hold, mode: .addedWeight, unit: .kg, locale: us), "BW × 50")
        XCTAssertEqual(LiftText.setWithUnit(LiftSet(reps: 12, load: 10, completedAt: start), mode: .perHand, unit: .kg, locale: us), "10 × 12 kg")
    }

    func testTheLengthStepsByFiveMinuteMarks() {
        XCTAssertEqual(SessionEditView.stepped(48 * 60, up: true), 50 * 60)
        XCTAssertEqual(SessionEditView.stepped(48 * 60, up: false), 45 * 60)
        XCTAssertEqual(SessionEditView.stepped(50 * 60, up: false), 45 * 60)
        XCTAssertEqual(SessionEditView.stepped(5 * 60, up: false), 5 * 60)
        XCTAssertEqual(SessionEditView.stepped(300 * 60, up: true), 300 * 60)
    }
}
