import XCTest
@testable import FlowState

final class MaintenanceTests: XCTestCase {
    private let today = Day(year: 2026, month: 11, day: 28)
    private let man = Profile(birthday: Day(year: 1996, month: 1, day: 1), sex: .male, heightCentimeters: 178)
    private let food = Nutrients(energy: 2_320, protein: 150, carbs: 250, fat: 80)

    func testSyntheticDayComesTo2238() throws {
        let digestion = try XCTUnwrap(food.digestionEnergy)
        XCTAssertEqual(digestion, 170, accuracy: 1e-9)
        let inputs = storedDay(today, distance: 7_500)
        let estimate = try XCTUnwrap(Maintenance.estimate(today, inputs: inputs, kilograms: 80, profile: man, digestion: digestion).value)
        XCTAssertEqual(estimate.bmr, 1_767.5, accuracy: 1e-9)
        XCTAssertEqual(estimate.walking, 300, accuracy: 1e-9)
        XCTAssertEqual(estimate.running, 0)
        XCTAssertEqual(estimate.total.rounded(), 2_238)
    }

    func testRunsAreCountedApartFromWalkingAndLiftingIsShownBeside() throws {
        let run = WorkoutRecord(
            activity: WorkoutRecord.running, start: TestCalendar.date(2026, 11, 28, 7), end: TestCalendar.date(2026, 11, 28, 7, 30),
            activeEnergy: 400, fromWatch: true, distance: 5_000, elevationGain: 50
        )
        let lift = WorkoutRecord(
            activity: 50, start: TestCalendar.date(2026, 11, 28, 18), end: TestCalendar.date(2026, 11, 28, 19),
            activeEnergy: 250, fromWatch: true
        )
        let inputs = storedDay(today, distance: 12_500, activeEnergy: 600, basalEnergy: 1_700, workouts: [run, lift])
        let estimate = try XCTUnwrap(Maintenance.estimate(today, inputs: inputs, kilograms: 80, profile: man, digestion: 0).value)
        XCTAssertEqual(try XCTUnwrap(estimate.walkingKilometres), 7.5, accuracy: 1e-9)
        XCTAssertEqual(estimate.runKilometres, 5)
        XCTAssertEqual(estimate.running, 80 * (5 + 0.225), accuracy: 1e-9)
        XCTAssertEqual(estimate.otherWorkoutEnergy, 250)
        XCTAssertEqual(estimate.appleEnergy, 2_300)
        XCTAssertEqual(estimate.total, estimate.bmr + 300 + 418, accuracy: 1e-9)
    }

    func testFemaleBMR() {
        XCTAssertEqual(Maintenance.bmr(kilograms: 60, centimetres: 165, age: 30, sex: .female), 1_320.25, accuracy: 1e-9)
    }

    func testWaitsForWhatIsMissing() {
        XCTAssertEqual(
            Maintenance.estimate(today, inputs: nil, kilograms: nil, profile: man, digestion: 0),
            .waiting(.missing("a weigh-in in the last 7 days"))
        )
        XCTAssertEqual(
            Maintenance.estimate(today, inputs: nil, kilograms: 80, profile: Profile(), digestion: 0),
            .waiting(.missing("height in Apple Health"))
        )
    }

    func testDigestionWithUnknownMacros() {
        XCTAssertEqual(try XCTUnwrap(Nutrients(energy: 400, protein: 20).digestionEnergy), 20, accuracy: 1e-9)
        XCTAssertNil(Nutrients.unknown.digestionEnergy)
    }

    func testAgeOnBirthday() {
        let profile = Profile(birthday: Day(year: 1996, month: 11, day: 29))
        XCTAssertEqual(profile.age(on: today), 29)
        XCTAssertEqual(profile.age(on: Day(year: 2026, month: 11, day: 29)), 30)
        XCTAssertNil(Profile().age(on: today))
    }
}
