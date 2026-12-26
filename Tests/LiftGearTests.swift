import XCTest
@testable import FlowState

/// The weights you own, the loads they make, and the ways past a stall.
final class LiftGearTests: XCTestCase {
    /// 20, 10 and 5 kg plates only.
    private var home: LiftGear { LiftGear(plates: ["kg": [20, 10, 5]]) }

    func testNothingChosenKeepsTheUsualSteps() {
        let gear = LiftGear()
        XCTAssertEqual(gear.stepped(60, up: true, mode: .platesPerSide, unit: .kg), 62.5)
        XCTAssertEqual(gear.stepped(22, up: true, mode: .perHand, unit: .kg), 24.5)
        XCTAssertEqual(gear.stepped(2, up: false, mode: .stack, unit: .kg), 0)
        XCTAssertEqual(gear.rounded(41, mode: .total, unit: .kg), 40)
    }

    func testStepsKeepToYourPlates() {
        XCTAssertEqual(home.stepped(40, up: true, mode: .platesPerSide, unit: .kg), 45)
        XCTAssertEqual(home.stepped(40, up: false, mode: .platesPerSide, unit: .kg), 35)
        XCTAssertEqual(home.stepped(0, up: false, mode: .platesPerSide, unit: .kg), 0)
        XCTAssertEqual(home.stepped(60, up: true, mode: .total, unit: .kg), 70, "both sides go up together")
        XCTAssertEqual(home.stepped(10, up: true, mode: .total, unit: .kg), 12.5, "lighter than the bar")
        XCTAssertEqual(home.rounded(43, mode: .platesPerSide, unit: .kg), 45)
        XCTAssertEqual(home.stepped(40, up: true, mode: .platesPerSide, unit: .lb), 45, "pounds keep their own set")
        XCTAssertEqual(home.jump(40, up: true, mode: .platesPerSide, unit: .kg), 5)
        XCTAssertEqual(home.jump(0, up: false, mode: .platesPerSide, unit: .kg), 2.5)
    }

    func testDumbbellAndMachineSteps() {
        var gear = LiftGear()
        gear.setDumbbells(2, .kg)
        gear.setMachines(7, .kg)
        XCTAssertEqual(gear.stepped(22, up: true, mode: .perHand, unit: .kg), 24)
        XCTAssertEqual(gear.stepped(35, up: true, mode: .stack, unit: .kg), 42)
        XCTAssertEqual(gear.step(.platesPerSide, .kg), 2.5)
        gear.setDumbbells(LiftPlan.loadStep(.kg), .kg)
        XCTAssertNil(gear.dumbbellStep, "the usual step is stored as none")
    }

    func testChoosingPlates() {
        var gear = LiftGear()
        gear.toggle(1.25, .kg)
        XCTAssertEqual(gear.sizes(.kg), [25, 20, 15, 10, 5, 2.5])
        gear.toggle(1.25, .kg)
        XCTAssertNil(gear.plates)
        var one = LiftGear(plates: ["kg": [20]])
        one.toggle(20, .kg)
        XCTAssertEqual(one.sizes(.kg), [20], "the last plate stays")
    }

    func testChoicesAreSavedInPreferences() throws {
        var preferences = Preferences()
        XCTAssertEqual(preferences.gear, LiftGear())
        preferences.gear.toggle(2.5, .lb)
        preferences.gear.setMachines(15, .lb)
        let read = try JSONDecoder().decode(Preferences.self, from: JSONEncoder().encode(preferences))
        XCTAssertEqual(read.gear.sizes(.lb), [45, 35, 25, 10, 5])
        XCTAssertEqual(read.gear.machines(.lb), 15)
    }

    func testPlatesFindAWeightHeaviestFirstWouldMiss() {
        let made = LiftPlates.plates(30, unit: .kg, sizes: [25, 10])
        XCTAssertEqual(made.stacks, [LiftPlates.Stack(size: 10, count: 3)])
        XCTAssertEqual(made.left, 0)
        XCTAssertEqual(LiftPlates.plates(33, unit: .kg, sizes: [25, 10]).left, 3)
        XCTAssertEqual(LiftPlates.nearest(21, up: true, sizes: [25, 10]), 25)
        XCTAssertEqual(LiftPlates.nearest(29, up: false, sizes: [25, 10]), 25)
        XCTAssertEqual(LiftPlates.nearest(9, up: false, sizes: [25, 10]), 0)
        XCTAssertEqual(LiftPlates.plates(1e300, unit: .kg).left, 1e300, "a slip of the keyboard is left alone")
    }

    func testASuggestionGoesUpToALoadYouCanMake() {
        let sets = (0..<3).map { LiftSet(reps: 12, load: 40, completedAt: TestCalendar.date(2026, 11, 28, 18 + $0)) }
        let last = LiftExercise(name: "Bench press", loadMode: .platesPerSide, unit: .kg, sets: sets)
        let today = LiftExercise(name: "Bench press", loadMode: .platesPerSide, unit: .kg)
        XCTAssertEqual(LiftPlan.suggestion(today, last: last, range: .usual, planned: 3)?.load, 42.5)
        XCTAssertEqual(LiftPlan.suggestion(today, last: last, range: .usual, planned: 3, gear: home)?.load, 45)
    }

    func testWaysPastAStall() {
        func help(_ load: Double, _ mode: LoadMode, _ gear: LiftGear = LiftGear()) -> StallHelp {
            let set = LiftSet(reps: 8, load: load, completedAt: TestCalendar.date(2026, 11, 28, 18))
            let last = LiftExercise(name: "Row", loadMode: mode, unit: .kg, sets: [set])
            return StallHelp(last, last: last, gear: gear)
        }
        XCTAssertEqual(help(60, .stack).lighter, 55)
        XCTAssertEqual(help(60, .stack).moreReps, 10)
        XCTAssertEqual(help(45, .platesPerSide, home).lighter, 40)
        XCTAssertEqual(help(5, .platesPerSide, home).lighter, 0, "just the bar")
        XCTAssertNil(help(20, .total).lighter, "the bar is as light as it gets")
        XCTAssertNil(help(2.5, .perHand).lighter)
        XCTAssertNil(help(0, .addedWeight).lighter)
        XCTAssertEqual(help(0, .timed).moreReps, 18)
        XCTAssertNil(StallHelp(LiftExercise(name: "Row", loadMode: .stack), last: nil).load)
    }
}
