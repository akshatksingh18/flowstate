import SwiftData
import XCTest
@testable import FlowState

final class LiftTests: XCTestCase {
    private let start = TestCalendar.date(2026, 11, 28, 18)

    private func set(_ load: Double, _ reps: Int) -> LiftSet {
        LiftSet(reps: reps, load: load, completedAt: start)
    }

    /// A finished workout with one bench-press exercise, `daysAgo` before `start`.
    private func bench(_ sets: [LiftSet], daysAgo: Int, unit: LoadUnit = .lb) -> LiftWorkout {
        let date = start.addingTimeInterval(-Double(daysAgo) * 86_400)
        return LiftWorkout(startedAt: date, endedAt: date.addingTimeInterval(3_600),
                           exercises: [LiftExercise(name: "Bench press", loadMode: .platesPerSide, unit: unit, sets: sets)])
    }

    func testScoreCoversOneToTenRepsWithLoad() {
        XCTAssertEqual(LiftProgress.setScore(set(90, 10)) ?? 0, 120, accuracy: 0.001)
        XCTAssertNil(LiftProgress.setScore(set(90, 11)))
        XCTAssertNil(LiftProgress.setScore(set(0, 8)))
    }

    func testBestSetIgnoresLoggingOrder() {
        let sets = [set(100, 10), set(110, 15), set(120, 1)]
        XCTAssertEqual(LiftProgress.bestSet(sets), sets[1])
        XCTAssertEqual(LiftProgress.bestSet(sets.reversed()), sets[1])
        XCTAssertEqual(LiftProgress.bestSet([set(0, 12), set(0, 15)])?.reps, 15)
        XCTAssertNil(LiftProgress.bestSet([]))
    }

    func testCompareOnlyClaimsUnambiguousSteps() {
        XCTAssertEqual(LiftProgress.compare(set(100, 8), with: set(100, 8)), .same)
        XCTAssertEqual(LiftProgress.compare(set(105, 8), with: set(100, 8)), .better)
        XCTAssertEqual(LiftProgress.compare(set(50, 15), with: set(50, 12)), .better)
        XCTAssertEqual(LiftProgress.compare(set(60, 12), with: set(50, 15)), .incomparable)
        XCTAssertEqual(LiftProgress.compare(set(40, 11), with: set(50, 12)), .worse)
    }

    func testHistoryComparesOnlyTheSameSetupAndUnit() {
        let today = LiftExercise(name: " bench PRESS ", loadMode: .platesPerSide)
        let workouts = [bench([set(100, 5)], daysAgo: 7), bench([set(45, 5)], daysAgo: 3, unit: .kg)]
        XCTAssertEqual(LiftProgress.history(of: today, in: workouts).count, 1)
    }

    func testTrendUpStalledAndIncomparable() {
        let today = LiftExercise(name: "Bench press", loadMode: .platesPerSide)
        let rising = [bench([set(100, 5)], daysAgo: 14), bench([set(105, 5)], daysAgo: 7), bench([set(110, 5)], daysAgo: 1)]
        guard case let .up(change, byEstimate, sessions, _, _) = LiftProgress.trend(LiftProgress.history(of: today, in: rising)) else {
            return XCTFail("Expected up")
        }
        XCTAssertEqual(change, 10, accuracy: 0.001)
        XCTAssertTrue(byEstimate)
        XCTAssertEqual(sessions, 3)

        let stalled = [bench([set(120, 5)], daysAgo: 30)] + (1...4).map { bench([set(100, 5)], daysAgo: $0) }
        XCTAssertEqual(LiftProgress.trend(LiftProgress.history(of: today, in: stalled)), .stalled)

        let otherLoads = [bench([set(50, 12)], daysAgo: 7), bench([set(60, 12)], daysAgo: 1)]
        XCTAssertEqual(LiftProgress.trend(LiftProgress.history(of: today, in: otherLoads)), .incomparable)
        XCTAssertEqual(LiftProgress.trend([]), .tooFew)
    }

    func testRecordsNeedAComparableEarlierSet() {
        let earlier = [bench([set(100, 5), set(90, 8)], daysAgo: 7)]
        var today = bench([set(100, 6), set(95, 8)], daysAgo: 0)
        today.endedAt = nil
        let records = LiftProgress.records(in: today, earlier: earlier)
        XCTAssertEqual(records.map(\.kind), [.moreReps, .moreLoad])
        XCTAssertEqual(records.map(\.set.load), [100, 95])
        XCTAssertTrue(LiftProgress.records(in: today, earlier: []).isEmpty)
    }

    func testFirstSetMovesExerciseAfterThoseDone() throws {
        var workout = LiftWorkout(startedAt: start)
        let squat = try workout.addExercise("Squat", loadMode: .platesPerSide)
        let row = try workout.addExercise("Row", loadMode: .stack)
        let curl = try workout.addExercise("Curl", loadMode: .perHand)
        try workout.addSet(to: curl, reps: 10, load: 25, at: start)
        try workout.addSet(to: squat, reps: 5, load: 135, at: start)
        XCTAssertEqual(workout.exercises.map(\.name), ["Curl", "Squat", "Row"])
        XCTAssertThrowsError(try workout.addSet(to: row, reps: 0, load: 50, at: start))

        try workout.finish(at: start.addingTimeInterval(-60))
        XCTAssertEqual(workout.exercises.map(\.name), ["Curl", "Squat"])
        XCTAssertEqual(workout.endedAt, start)
        XCTAssertThrowsError(try workout.addExercise("Dip", loadMode: .addedWeight)) { XCTAssertEqual($0 as? LiftWorkout.Failure, .finished) }
    }

    func testSplitSyncKeepsLoggedWorkAndSkips() throws {
        let press = LiftSplit.Exercise(name: "Press", loadMode: .perHand)
        let fly = LiftSplit.Exercise(name: "Fly", loadMode: .stack)
        let dip = LiftSplit.Exercise(name: "Dip", loadMode: .addedWeight)
        var split = LiftSplit(name: "Push", exercises: [press, fly, dip])
        var workout = LiftWorkout(split: split, startedAt: start)
        XCTAssertEqual(workout.exercises.map(\.name), ["Press", "Fly", "Dip"])

        let flyID = try XCTUnwrap(workout.exercises.first { $0.name == "Fly" }?.id)
        let dipID = try XCTUnwrap(workout.exercises.first { $0.name == "Dip" }?.id)
        try workout.addSet(to: flyID, reps: 12, load: 80, at: start)
        try workout.skip(dipID)
        XCTAssertEqual(workout.skipped, [dip.id])

        split.exercises = [LiftSplit.Exercise(id: press.id, name: "Incline press", loadMode: .perHand), dip,
                           LiftSplit.Exercise(name: "Pushdown", loadMode: .stack)]
        workout.sync(with: split)
        XCTAssertEqual(workout.exercises.map(\.name), ["Fly", "Incline press", "Pushdown"])
        XCTAssertNil(workout.exercises[0].splitExerciseID)
    }

    @MainActor
    func testLogKeepsOneActiveWorkoutAndDropsEmptyOnes() throws {
        let container = try Persistence.makeContainer(inMemory: true)
        let log = LiftLog(context: container.mainContext)
        let empty = try log.start(at: start)
        XCTAssertThrowsError(try log.start(at: start)) { XCTAssertEqual($0 as? LiftLog.Failure, .workoutAlreadyActive) }
        try log.finish(empty, at: start)
        XCTAssertNil(try log.active())
        XCTAssertTrue(try log.finished().isEmpty)

        var workout = try log.start(at: start)
        let id = try workout.addExercise("Bench press", loadMode: .platesPerSide)
        try workout.addSet(to: id, reps: 5, load: 100, at: start)
        try log.finish(workout, at: start.addingTimeInterval(1_800))
        XCTAssertEqual(try log.finished().map(\.setCount), [1])
        XCTAssertEqual(try log.lastPerformance(of: LiftExercise(name: "bench press", loadMode: .platesPerSide))?.best.load, 100)
    }

    @MainActor
    func testSplitNamesAreUnique() throws {
        let container = try Persistence.makeContainer(inMemory: true)
        let log = LiftLog(context: container.mainContext)
        try log.save(LiftSplit(name: "Push", exercises: []))
        XCTAssertThrowsError(try log.save(LiftSplit(name: " push", exercises: []))) { XCTAssertEqual($0 as? LiftLog.Failure, .duplicateSplitName) }
        XCTAssertThrowsError(try log.save(LiftSplit(name: "", exercises: []))) { XCTAssertEqual($0 as? LiftLog.Failure, .emptySplitName) }
    }
}
