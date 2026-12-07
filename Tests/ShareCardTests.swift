import XCTest
@testable import FlowState

/// What a shared workout image shows.
final class ShareCardTests: XCTestCase {
    private let calendar = TestCalendar.utc
    private let start = TestCalendar.date(2026, 12, 6, 17, 30)
    private let today = Day(year: 2026, month: 12, day: 6)

    func testARunSharesItsDateRouteAndFirstNumbers() {
        let record = WorkoutRecord(activity: WorkoutRecord.running, start: start, end: start.addingTimeInterval(600), activeEnergy: nil,
                                   fromWatch: true, distance: 1_800)
        let route = (0...10).map { RoutePoint(latitude: 0, longitude: Double($0) / 1_000, time: start.addingTimeInterval(Double($0) * 60)) }
        let model = WorkoutDetailModel.make(record: record, day: today, today: today, detail: WorkoutDetail(route: route), anchors: nil,
                                            calendar: calendar)
        let card = model.shareCard
        XCTAssertTrue(card.title.hasPrefix("Run · "))
        XCTAssertFalse(card.title.contains("today"), "a shared picture outlives today")
        XCTAssertEqual(card.numbers.map(\.label), Array(model.stats.prefix(3).map(\.label)))
        XCTAssertEqual(card.route, route)
        XCTAssertTrue(card.lines.isEmpty)
    }

    func testALiftSessionSharesEachExercisesBestSet() {
        let sets = [LiftSet(reps: 8, load: 185, completedAt: start), LiftSet(reps: 6, load: 205, completedAt: start)]
        let bench = LiftExercise(name: "Bench press", loadMode: .total, sets: sets)
        let dips = LiftExercise(name: "Dips", loadMode: .addedWeight, sets: [LiftSet(reps: 12, load: 0, completedAt: start)])
        let workout = LiftWorkout(startedAt: start, endedAt: start.addingTimeInterval(3_000), exercises: [bench, dips], splitName: "Push")
        let card = LiftShare.card(workout, minutes: 50, records: 1, calendar: calendar)
        XCTAssertTrue(card.title.hasPrefix("Push · "))
        XCTAssertEqual(card.lines, [ShareCard.Line(label: "Bench press", value: "2 sets · 205 × 6 lb"),
                                    ShareCard.Line(label: "Dips", value: "1 set · BW × 12")])
        XCTAssertEqual(card.foot, "50 min · 3 sets · 1 record")
    }

    func testASharedSetShowsTheWholeBarAndMarksDumbbells() {
        let squat = LiftExercise(name: "Squat", loadMode: .platesPerSide, sets: [LiftSet(reps: 8, load: 85, completedAt: start)])
        let curl = LiftExercise(name: "Curl", loadMode: .perHand, sets: [LiftSet(reps: 10, load: 30, completedAt: start)])
        // 85 lb a side on a 45 lb bar is 215 lb.
        XCTAssertEqual(LiftShare.bestText(squat.sets[0], squat), "215 × 8 lb")
        XCTAssertEqual(LiftShare.bestText(curl.sets[0], curl), "30 × 10 lb each")
    }

    func testManyExercisesFoldIntoAMoreLine() {
        let exercises = (1...8).map { LiftExercise(name: "Lift \($0)", loadMode: .total, sets: [LiftSet(reps: 5, load: 100, completedAt: start)]) }
        let card = LiftShare.card(LiftWorkout(startedAt: start, exercises: exercises), minutes: 40, records: 0, calendar: calendar)
        XCTAssertEqual(card.lines.count, ShareCard.maximumLines)
        XCTAssertEqual(card.lines.last?.label, "and 3 more")
        XCTAssertEqual(card.foot, "40 min · 8 sets")
    }
}
