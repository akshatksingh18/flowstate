import XCTest
@testable import FlowState

/// Add exercise's For your fewest: exercises done before for the two muscles trained least.
final class FewestPicksTests: XCTestCase {
    private let book = MuscleBook(splits: [], finished: [])

    /// Chest most, then shoulders, calves fewest and hamstrings next.
    private let span = MuscleSpan(rows: [
        MuscleWeek.Row(muscle: .chest, sets: 12, usual: nil),
        MuscleWeek.Row(muscle: .shoulders, sets: 6, usual: nil),
        MuscleWeek.Row(muscle: .hamstrings, sets: 3, usual: nil),
        MuscleWeek.Row(muscle: .calves, sets: 2, usual: nil),
    ], weeksLifted: 6)

    private func exercise(_ name: String, _ muscles: MuscleWork? = nil) -> LiftSplit.Exercise {
        LiftSplit.Exercise(name: name, loadMode: .stack, muscles: muscles)
    }

    func testMainMusclesComeFirstThenHelpers() throws {
        let done = [
            exercise("Bench press"),
            exercise("Hip thrust", MuscleWork(main: [.glutes], helping: [.hamstrings])),
            exercise("Leg curl", MuscleWork(main: [.hamstrings])),
            exercise("Calf raise"),
        ]
        let picks = try XCTUnwrap(FewestPicks.compute(span: span, doneBefore: done, book: book))
        XCTAssertEqual(picks.muscles, [.calves, .hamstrings])
        XCTAssertEqual(picks.picks.map(\.exercise.name), ["Leg curl", "Calf raise", "Hip thrust"])
        XCTAssertEqual(picks.picks.map(\.muscles), [[.hamstrings], [.calves], [.hamstrings]])
    }

    func testLeavesOutWhatIsAlreadyThereAndStopsAtFour() throws {
        let done = (1...6).map { exercise("Calf raise \($0)") } + [exercise("Leg curl", MuscleWork(main: [.hamstrings]))]
        let picks = try XCTUnwrap(FewestPicks.compute(span: span, doneBefore: done, book: book, excluding: ["calf raise 1"]))
        XCTAssertEqual(picks.picks.map(\.exercise.name), ["Calf raise 2", "Calf raise 3", "Calf raise 4", "Calf raise 5"])
    }

    func testNothingWithoutTheTwelveWeeksOrAMatch() {
        XCTAssertNil(FewestPicks.compute(span: nil, doneBefore: [exercise("Calf raise")], book: book))
        XCTAssertNil(FewestPicks.compute(span: span, doneBefore: [exercise("Bench press")], book: book))
        let two = MuscleSpan(rows: Array(span.rows.prefix(2)), weeksLifted: 4)
        XCTAssertNil(FewestPicks.compute(span: two, doneBefore: [exercise("Bench press")], book: book))
    }
}
