import XCTest
@testable import FlowState

/// Keeping a session's changes in its split workout, and the workout's own note.
final class SplitChangesTests: XCTestCase {
    private let start = TestCalendar.date(2026, 12, 13, 18)

    private let lat = LiftSplit.Exercise(name: "Lat pulldown", loadMode: .stack, restSeconds: 120)
    private let row = LiftSplit.Exercise(name: "Barbell row", loadMode: .platesPerSide)
    private let face = LiftSplit.Exercise(name: "Face pull", loadMode: .stack)
    private let shrug = LiftSplit.Exercise(name: "Shrug", loadMode: .perHand)
    private var split: LiftSplit { LiftSplit(id: splitID, name: "Pull A", exercises: [lat, row, face, shrug], createdAt: start) }
    private let splitID = UUID()

    private func log(_ workout: inout LiftWorkout, _ name: String, sets: Int) throws {
        let id = try XCTUnwrap(workout.exercises.first { $0.name == name }?.id)
        for _ in 0..<sets { try workout.addSet(to: id, reps: 10, load: 50, at: start) }
    }

    /// Lat pulldown swapped for Pull-up, a fourth Face pull, Hammer curl added after the row, no Shrug.
    private func session() throws -> LiftWorkout {
        var workout = LiftWorkout(split: split, startedAt: start)
        let latID = try XCTUnwrap(workout.exercises.first?.id)
        try workout.swap(latID, for: LiftSplit.Exercise(name: "Pull-up", loadMode: .addedWeight))
        try log(&workout, "Pull-up", sets: 3)
        try log(&workout, "Barbell row", sets: 3)
        try workout.addExercise("Hammer curl", loadMode: .perHand)
        try log(&workout, "Hammer curl", sets: 3)
        try log(&workout, "Face pull", sets: 4)
        return workout
    }

    func testEachDifferenceIsListedWithItsDefault() throws {
        let changes = SplitChanges.compute(LiftPlan.preview(try session(), at: start), split: split)
        XCTAssertEqual(changes.map(\.name), ["Pull-up", "Hammer curl", "Face pull", "Shrug"])
        XCTAssertEqual(changes.map(\.kind), [
            .swapped(splitExerciseID: lat.id, planned: "Lat pulldown"), .added(after: row.id),
            .sets(splitExerciseID: face.id, planned: 3), .skipped(splitExerciseID: shrug.id),
        ])
        XCTAssertEqual(changes.map(\.keptByDefault), [true, false, true, false])
        XCTAssertEqual(changes.map(\.sets), [3, 3, 4, 0])
        XCTAssertEqual(changes.map(LiftText.splitChange), ["Pull-up for Lat pulldown", "Hammer curl added", "Face pull: 4 sets", "Skipped: Shrug"])
        XCTAssertEqual(LiftText.splitChangeDetail(changes[1], in: split), "3 sets, after Barbell row")
        XCTAssertEqual(LiftText.splitChangeDetail(changes[2], in: split), "The split has 3")
    }

    func testKeepingChangesTheSplitOnly() throws {
        let changes = SplitChanges.compute(LiftPlan.preview(try session(), at: start), split: split)

        let kept = SplitChanges.apply(changes.filter(\.keptByDefault), to: split)
        XCTAssertEqual(kept.exercises.map(\.name), ["Pull-up", "Barbell row", "Face pull", "Shrug"])
        XCTAssertEqual(kept.exercises[0].id, lat.id)
        XCTAssertEqual(kept.exercises[0].rest, 120)
        XCTAssertEqual(kept.exercises[0].loadMode, .addedWeight)
        XCTAssertEqual(kept.exercises[2].sets, 4)

        let all = SplitChanges.apply(changes, to: split)
        XCTAssertEqual(all.exercises.map(\.name), ["Pull-up", "Barbell row", "Hammer curl", "Face pull"])
        XCTAssertEqual(all.exercises[2].sets, 3)
        XCTAssertEqual(SplitChanges.apply([], to: split), split)
    }

    func testAKeptChangeLeavesTheListAndUndoBringsItBack() throws {
        var workout = try session()
        let changes = SplitChanges.compute(LiftPlan.preview(workout, at: start), split: split)
        let kept = SplitChanges.apply(changes.filter(\.keptByDefault), to: split)

        // Saving the split syncs the session still open on the summary.
        workout.sync(with: kept)
        let after = SplitChanges.compute(LiftPlan.preview(workout, at: start), split: kept)
        XCTAssertEqual(after.map(\.name), ["Hammer curl", "Shrug"])

        // Undo saves the split as it was; the linked Pull-up still reads as a swap.
        workout.sync(with: split)
        let undone = SplitChanges.compute(LiftPlan.preview(workout, at: start), split: split)
        XCTAssertEqual(undone.first?.kind, .swapped(splitExerciseID: lat.id, planned: "Lat pulldown"))
        XCTAssertEqual(undone.count, 4)
    }

    func testShortSessionsAndOtherWorkoutsOfferNothing() throws {
        var short = LiftWorkout(split: split, startedAt: start, minutes: 10)
        XCTAssertNotNil(short.setsEach)
        try log(&short, "Lat pulldown", sets: 2)
        XCTAssertTrue(SplitChanges.compute(LiftPlan.preview(short, at: start), split: split).isEmpty)

        let other = LiftSplit(name: "Push A", exercises: [row], createdAt: start)
        XCTAssertTrue(SplitChanges.compute(LiftPlan.preview(try session(), at: start), split: other).isEmpty)
    }

    func testAWorkoutNoteIsTrimmedAndCapped() {
        var split = split
        XCTAssertNil(split.note)
        split.setNote("  Rack 2 has the safety bars.  ")
        XCTAssertEqual(split.note, "Rack 2 has the safety bars.")
        split.setNote(String(repeating: "a", count: 300))
        XCTAssertEqual(split.note?.count, ExerciseNote.maxLength)
        split.setNote("   ")
        XCTAssertNil(split.note)
    }
}
