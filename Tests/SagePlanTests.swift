import XCTest
@testable import FlowState

final class SagePlanTests: XCTestCase {
    private let friday = Day(year: 2026, month: 12, day: 18)
    private let calendar = TestCalendar.utc

    func testAWeekEditNeverChangesTheRecurringPlan() throws {
        var prefs = Preferences()
        prefs.liftDays = [6]
        prefs.runDays = [7]
        var plan = prefs.schedule(on: friday, calendar: calendar)
        plan.liftDays = [1]
        prefs.setWeek(plan, on: friday, calendar: calendar)
        let decoded = try JSONDecoder().decode(Preferences.self, from: JSONEncoder().encode(prefs))
        XCTAssertEqual(decoded.schedule(on: friday, calendar: calendar).liftDays, [1])
        let monday = friday.adding(days: 3, calendar: calendar)
        XCTAssertEqual(decoded.schedule(on: monday, calendar: calendar).liftDays, [6])
        XCTAssertEqual(decoded.schedule(on: monday, calendar: calendar).runDays, [7])
        XCTAssertEqual(decoded.liftDays, [6])
    }

    func testSessionFiltersOnlyTheChosenDayAndSplit() {
        let one = LiftSplit.Exercise(name: "Dumbbell press", loadMode: .perHand)
        let two = LiftSplit.Exercise(name: "Cable press", loadMode: .stack)
        let split = LiftSplit(name: "Push", exercises: [one, two])
        var prefs = Preferences()
        prefs.sessionDay = friday
        prefs.sessionSplit = split.id
        prefs.sessionMinutes = 20
        prefs.sessionDumbbells = true
        let session = SessionChoice(split, preferences: prefs, day: friday)
        XCTAssertEqual(session.preview.map(\.id), [one.id])
        XCTAssertEqual(session.omitted, [two.name])
        XCTAssertEqual(session.split.id, split.id)
        XCTAssertEqual(session.minutes, 20)
        let tomorrow = friday.adding(days: 1, calendar: calendar)
        XCTAssertEqual(SessionChoice(split, preferences: prefs, day: tomorrow).split, split)
        prefs.sessionSplit = UUID()
        XCTAssertEqual(SessionChoice(split, preferences: prefs, day: friday).split, split)
    }

    func testPreviewAndHeadlineUseTheSameAllowance() throws {
        let earlier = friday.adding(days: -1, calendar: calendar)
        let bank = try XCTUnwrap(CalorieBank.make(today: friday, weekday: 2, goal: { _ in 2700 },
                                                  eaten: [earlier: 2688, friday: 1427], maintenance: [:],
                                                  bmr: nil, spread: .even, calendar: calendar))
        XCTAssertEqual(bank.todayAllowance, 2704)
        XCTAssertEqual(bank.allocation(on: friday, goal: 2700, allToday: true), 2712)
        XCTAssertEqual(bank.allocation(on: friday.adding(days: 1, calendar: calendar), goal: 2600, allToday: true), 2600)
        var food = FoodToday(eaten: Nutrients(energy: 1427), entryCount: 2,
                             goal: Nutrients(energy: 2700), maintenance: nil, bank: bank)
        XCTAssertEqual(FoodHeadline.make(food, isToday: true)?.text, Units().energyText(1277) + " kcal left")
        XCTAssertEqual(food.goal?.energy, 2700)
        food.incompleteEnergy = true
        XCTAssertEqual(FoodHeadline.make(food, isToday: true)?.text, "Food logged · Energy incomplete")
        food.isPartial = true
        XCTAssertEqual(FoodHeadline.make(food, isToday: true)?.text, Units().energyText(1427) + " kcal logged · Partial log")
        XCTAssertNil(FoodHeadline.make(FoodToday(eaten: Nutrients(), entryCount: 0, goal: nil, maintenance: nil, bank: nil, isPartial: true),
                                       isToday: true), "nothing logged says nothing")
    }

    func testNoMissingDayIsTreatedAsZero() {
        let dates = (1...14).map { friday.adding(days: -$0, calendar: calendar) }
        let values = dates.dropLast().map { DayValue(day: $0, value: 900) }
        let model = TrendsModel(today: friday, units: [:], series: [.steps: values])
        let pairs = model.pairs(.steps, calendar: calendar)
        XCTAssertEqual(pairs.count, 7)
        XCTAssertNil(pairs.first?.delta)
        XCTAssertNil(TrendsModel.explanation(pairs))
        XCTAssertEqual(pairs.last?.delta, 0)
    }

    func testReadingThresholdAndReplayOrder() {
        let a = ObservationSample(day: friday, seconds: 27000, tags: ["Reading"])
        let b = ObservationSample(day: friday, seconds: 26400, tags: [])
        let tagged = Array(repeating: a, count: TagEffect.minimumNights)
        let others = Array(repeating: b, count: TagEffect.minimumNights)
        XCTAssertNil(ObservationSample.difference([a], others))
        XCTAssertEqual(ObservationSample.difference(tagged, others), 600)
        let wake = friday.start(calendar: calendar).addingTimeInterval(25200)
        let drinks = [WaterDrink(drankAt: wake.addingTimeInterval(100), millilitres: 250)]
        let events = ReplayMoment.ordered(sleepEnd: wake, meals: [], water: drinks, done: [])
        XCTAssertEqual(events.map(\.title), ["Woke up", "Water"])
    }

    func testRunMatchChoosesLatestSimilarDistanceAndAvoidsOverlap() {
        func run(_ minutes: Double, _ metres: Double) -> WorkoutRecord {
            let start = friday.start(calendar: calendar).addingTimeInterval(minutes * 60)
            return WorkoutRecord(activity: WorkoutRecord.running, start: start, end: start.addingTimeInterval(1800),
                                 activeEnergy: nil, fromWatch: true, distance: metres)
        }
        let runs = [run(0, 5000), run(60, 4900), run(120, 5400), run(179, 5000)]
        let match = WorkoutDetailModel.earlierRun(run(180, 5000), runs: runs.map { (friday, $0) })
        XCTAssertEqual(match?.record, runs[1])
        XCTAssertNil(WorkoutDetailModel.earlierRun(run(180, 10000), runs: runs.map { (friday, $0) }))
    }

    func testQuietEndIsExclusiveAndSharingNeedsOptIn() {
        var prefs = Preferences()
        let saturday = friday.adding(days: 1, calendar: calendar)
        prefs.setQuiet(true, until: saturday)
        XCTAssertTrue(prefs.isQuiet(on: friday))
        XCTAssertFalse(prefs.isQuiet(on: saturday))
        prefs.setQuiet(true)
        XCTAssertTrue(prefs.isQuiet(on: saturday))
        let original = ShareCard(title: "Run", numbers: [.init(value: "25", label: "Minutes")], foot: "Details")
        XCTAssertEqual(original.sharing(details: false, map: false), ShareCard(title: "Run"))
        XCTAssertEqual(original.sharing(details: true, map: false), original)
    }
}
