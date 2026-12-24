import SwiftData
import XCTest
@testable import FlowState

final class LiftSwapTests: XCTestCase {
    private let us = Locale(identifier: "en_US")
    private let start = TestCalendar.date(2026, 11, 28, 18)

    private let bench = LiftSplit.Exercise(name: "Bench press", loadMode: .platesPerSide)
    private let row = LiftSplit.Exercise(name: "Row", loadMode: .stack)
    private let machine = LiftSplit.Exercise(name: "Machine chest press", loadMode: .stack)

    /// A finished workout `daysAgo` before `start` with one 2-set exercise per name and load.
    private func done(_ exercises: [(String, LoadMode, Double)], daysAgo: Int) -> LiftWorkout {
        let date = start.addingTimeInterval(-Double(daysAgo) * 86_400)
        return LiftWorkout(startedAt: date, endedAt: date.addingTimeInterval(3_600), exercises: exercises.map { name, mode, load in
            LiftExercise(name: name, loadMode: mode, sets: [LiftSet(reps: 10, load: load, completedAt: date),
                                                            LiftSet(reps: 8, load: load, completedAt: date)])
        })
    }

    // MARK: Swap

    func testSwapKeepsItsPlaceForTodayOnly() throws {
        let split = LiftSplit(name: "Push", exercises: [bench, row])
        var workout = LiftWorkout(split: split, startedAt: start)
        let id = try XCTUnwrap(workout.exercises.first?.id)
        let planned = try workout.swap(id, for: machine)
        XCTAssertEqual(planned.name, "Bench press")
        XCTAssertEqual(workout.exercises.map(\.name), ["Machine chest press", "Row"])
        XCTAssertEqual(workout.exercises[0].id, id)
        XCTAssertEqual(workout.exercises[0].insteadOf, "Bench press")
        XCTAssertNil(workout.exercises[0].splitExerciseID)
        XCTAssertEqual(workout.skipped, [bench.id])

        // A sync with the split doesn't bring the planned one back.
        workout.sync(with: split)
        XCTAssertEqual(workout.exercises.map(\.name), ["Machine chest press", "Row"])

        // A second swap still names the planned one.
        let fly = LiftSplit.Exercise(name: "Cable fly", loadMode: .stack)
        let swappedOut = try workout.swap(id, for: fly)
        XCTAssertEqual(swappedOut.name, "Machine chest press")
        XCTAssertEqual(workout.exercises[0].insteadOf, "Bench press")

        try workout.unswap(id, back: planned)
        XCTAssertEqual(workout.exercises.map(\.name), ["Bench press", "Row"])
        XCTAssertNil(workout.exercises[0].insteadOf)
        XCTAssertTrue(workout.skipped.isEmpty)
    }

    func testSwapKeepsThePlannedSets() throws {
        var workout = LiftWorkout(split: LiftSplit(name: "Push", exercises: [bench, row]), startedAt: start)
        let id = try XCTUnwrap(workout.exercises.first?.id)
        _ = try workout.swap(id, for: machine, plannedSets: 2)
        XCTAssertEqual(LiftPlan.plannedSets(workout.exercises[0], in: nil, last: nil), 2)
        // A second swap keeps them too.
        _ = try workout.swap(id, for: LiftSplit.Exercise(name: "Cable fly", loadMode: .stack))
        XCTAssertEqual(LiftPlan.plannedSets(workout.exercises[0], in: nil, last: nil), 2)
    }

    func testDropSetsNeverFillThePlan() throws {
        var workout = LiftWorkout(split: LiftSplit(name: "Push", exercises: [bench, row]), startedAt: start)
        workout.exercises[0].sets = [LiftSet(reps: 8, load: 45, completedAt: start),
                                     LiftSet(reps: 8, load: 35, completedAt: start, drop: true)]
        XCTAssertEqual(workout.setCount, 2)
        XCTAssertEqual(workout.workingCount, 1)
    }

    func testSwapRefusesStartedAndFinishedWork() throws {
        var workout = LiftWorkout(split: LiftSplit(name: "Push", exercises: [bench, row]), startedAt: start)
        let id = try XCTUnwrap(workout.exercises.first?.id)
        try workout.addSet(to: id, reps: 5, load: 135, at: start)
        XCTAssertThrowsError(try workout.swap(id, for: machine)) { XCTAssertEqual($0 as? LiftWorkout.Failure, .started) }
        XCTAssertThrowsError(try workout.swap(UUID(), for: machine)) { XCTAssertEqual($0 as? LiftWorkout.Failure, .exerciseNotFound) }
        let rowID = try XCTUnwrap(workout.exercises.first { $0.name == "Row" }?.id)
        try workout.finish(at: start.addingTimeInterval(1_800))
        XCTAssertThrowsError(try workout.swap(rowID, for: machine)) { XCTAssertEqual($0 as? LiftWorkout.Failure, .finished) }
    }

    // MARK: Choices

    func testChoicesShareTheMainMuscleWithTheirLastTime() throws {
        let finished = [
            done([("Machine chest press", .stack, 140), ("Cable fly", .stack, 30), ("Lat pulldown", .stack, 120)], daysAgo: 3),
            done([("Incline dumbbell press", .perHand, 50), ("Machine chest press", .stack, 130)], daysAgo: 10),
        ]
        let split = LiftSplit(name: "Push", exercises: [bench, LiftSplit.Exercise(name: "Cable fly", loadMode: .stack)])
        let workout = LiftWorkout(split: split, startedAt: start)
        let exercise = try XCTUnwrap(workout.exercises.first)
        let choices = LiftSwap.choices(for: exercise, in: workout, splits: [split], finished: finished)
        // Cable fly is already in the workout and Lat pulldown works the back.
        XCTAssertEqual(choices.map(\.exercise.name), ["Machine chest press", "Incline dumbbell press"])
        XCTAssertEqual(choices[0].last?.best.load, 140)
        XCTAssertEqual(SwapExerciseView.detail(choices[0], calendar: TestCalendar.utc, locale: us), "Last time 140 × 10 lb, Nov 25")

        var swapped = workout
        _ = try swapped.swap(exercise.id, for: choices[0].exercise)
        let again = try XCTUnwrap(swapped.exercises.first)
        XCTAssertEqual(LiftSwap.choices(for: again, in: swapped, splits: [split], finished: finished).map(\.exercise.name),
                       ["Incline dumbbell press"])
    }

    func testChoicesStopAtTheLimitAndNeedAMuscle() throws {
        let presses = (1...10).map { ("Chest press \($0)", LoadMode.stack, 100.0) }
        let finished = [done(presses, daysAgo: 2)]
        let workout = LiftWorkout(split: LiftSplit(name: "Push", exercises: [bench]), startedAt: start)
        let exercise = try XCTUnwrap(workout.exercises.first)
        XCTAssertEqual(LiftSwap.choices(for: exercise, in: workout, splits: [], finished: finished).count, LiftSwap.limit)

        let odd = LiftExercise(name: "Zercher thing", loadMode: .stack)
        XCTAssertTrue(LiftSwap.choices(for: odd, in: workout, splits: [], finished: finished).isEmpty)
        XCTAssertEqual(SwapExerciseView.detail(LiftSwap.Choice(exercise: machine, last: nil), locale: us), "Not done yet")
    }

    // MARK: Notes

    func testNoteIsTrimmedAndCapped() {
        let note = ExerciseNote(name: "  Bench press ", text: " " + String(repeating: "a", count: 250) + " ")
        XCTAssertEqual(note.name, "Bench press")
        XCTAssertEqual(note.text.count, ExerciseNote.maxLength)
    }

    @MainActor
    func testOneNotePerNameAndEmptyDeletes() throws {
        let container = try Persistence.makeContainer(inMemory: true)
        let log = LiftLog(context: container.mainContext)
        try log.setNote("Bench at 3", for: "Bench press", now: start)
        try log.setNote("Bench at 4", for: " bench PRESS", now: start.addingTimeInterval(60))
        XCTAssertEqual(try log.notes(), [LiftName.key("Bench press"): "Bench at 4"])
        try log.setNote("Rope", for: "Pushdown", now: start)
        XCTAssertEqual(try log.notes().count, 2)
        try log.setNote("  ", for: "Bench Press", now: start)
        XCTAssertEqual(try log.notes(), [LiftName.key("Pushdown"): "Rope"])
        XCTAssertThrowsError(try log.setNote("Grip", for: " ", now: start)) { XCTAssertEqual($0 as? LiftWorkout.Failure, .emptyName) }
    }

    @MainActor
    func testScreenDataReadsNotesByName() throws {
        let data = ScreenData(container: try Persistence.makeContainer(inMemory: true), storeError: nil)
        XCTAssertTrue(data.setNote("Seat at 5", for: "Leg press"))
        XCTAssertEqual(data.lifts().note("leg press"), "Seat at 5")
        XCTAssertNil(data.lifts().note("Squat"))
        XCTAssertNil(data.error)
    }
}
