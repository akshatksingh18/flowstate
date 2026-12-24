import SwiftData
import XCTest
@testable import FlowState

final class EverydayFlowTests: XCTestCase {
    private let today = Day(year: 2026, month: 12, day: 16)
    private var now: Date { today.start().addingTimeInterval(12 * 3600) }

    private func exercise(_ name: String) -> LiftExercise {
        LiftExercise(name: name, loadMode: .stack, unit: .kg)
    }

    func testDeferredExerciseResumesAfterOthersAndKeepsItsSets() throws {
        let a = exercise("Cable fly"), b = exercise("Row")
        var session = LiftWorkout(startedAt: now, exercises: [a, b])
        try session.addSet(to: a.id, reps: 10, load: 15, at: now)
        try session.queue(a.id, later: true)
        XCTAssertEqual(session.sessionOrder.map(\.id), [b.id, a.id])
        XCTAssertEqual(LiftPlan.current(session) { _ in 2 }, b.id)
        session = try JSONDecoder().decode(LiftWorkout.self, from: JSONEncoder().encode(session))
        try session.addSet(to: b.id, reps: 8, load: 20, at: now.addingTimeInterval(60))
        try session.addSet(to: b.id, reps: 8, load: 20, at: now.addingTimeInterval(120))
        XCTAssertEqual(LiftPlan.current(session) { _ in 2 }, a.id)
        try session.skipRemaining(a.id)
        XCTAssertEqual(session.setCount, 3)
        XCTAssertNil(LiftPlan.current(session) { _ in 2 })
    }

    func testDeferredSupersetMovesTogetherAndUndoRestoresOrder() throws {
        let a = exercise("Press"), b = exercise("Row"), c = exercise("Curl")
        var session = LiftWorkout(startedAt: now, exercises: [a, b, c])
        try session.pairWithNext(a.id)
        try session.queue(b.id, later: true)
        XCTAssertEqual(session.sessionOrder.map(\.id), [c.id, a.id, b.id])
        try session.queue(a.id, later: false)
        XCTAssertEqual(session.sessionOrder.map(\.id), [a.id, b.id, c.id])
        XCTAssertNil(session.laterIDs)
    }

    func testEstimatedFinishUsesRecentSetPaceAndRemainingRest() throws {
        let a = exercise("Row")
        var workout = LiftWorkout(startedAt: now, exercises: [a])
        for seconds in [0.0, 90, 180] {
            try workout.addSet(to: a.id, reps: 8, load: 20, at: now.addingTimeInterval(seconds))
        }
        let end = workout.estimatedEnd(now: now.addingTimeInterval(180), restEnd: now.addingTimeInterval(230), split: nil) { _ in 5 }
        XCTAssertEqual(end, now.addingTimeInterval(230 + Double(LiftPlan.setSeconds) + 90))
        XCTAssertNil(workout.estimatedEnd(now: now, restEnd: nil, split: nil) { _ in 3 })
    }

    func testDayStylesExpireAndRespectSessionEdits() {
        var p = Preferences()
        let split = LiftSplit(name: "Push", exercises: [.init(name: "Fly", loadMode: .stack),
                                                        .init(name: "DB press", loadMode: .perHand)], createdAt: now, position: 0)
        p.choose(.busy, on: today)
        XCTAssertEqual(SessionChoice(split, preferences: p, day: today).minutes, 20)
        p.choose(.travel, on: today)
        XCTAssertEqual(SessionChoice(split, preferences: p, day: today).preview.map(\.name), ["DB press"])
        XCTAssertEqual(SessionChoice(split, preferences: p, day: today.adding(days: 1)).preview.count, 2)
        p.sessionDay = today
        p.sessionSplit = split.id
        p.sessionDumbbells = false
        XCTAssertEqual(SessionChoice(split, preferences: p, day: today).preview.count, 2)
        p.choose(.rest, on: today)
        XCTAssertTrue(p.rest(through: today).contains(today))
        XCTAssertNil(p.restingSince)
        p.choose(.normal, on: today)
        XCTAssertFalse(p.rest(through: today).contains(today))
    }

    func testGentleTodayLeavesNoBudgetCarryAndQuietChoiceSurvives() {
        var p = Preferences()
        p.setQuiet(true, until: today.adding(days: 2))
        p.choose(.gentle, on: today)
        XCTAssertTrue(p.partial(today))
        XCTAssertEqual(p.style(on: today.adding(days: 1)), .normal)
        XCTAssertTrue(p.isQuiet(on: today.adding(days: 1)))
        p.setGentle(true, on: today)
        XCTAssertEqual(p.style(on: today.adding(days: 3)), .gentle)
        p.setGentle(false, on: today.adding(days: 3))
        XCTAssertTrue(p.partial(today.adding(days: 3)))
        XCTAssertFalse(p.isQuiet(on: today.adding(days: 3)))
    }

    @MainActor
    func testPartialDayIsExcludedAndCanBeRestored() throws {
        let container = try Persistence.makeContainer(inMemory: true)
        let data = ScreenData(container: container, storeError: nil)
        let log = FoodLog(context: container.mainContext)
        let yesterday = today.adding(days: -1)
        try log.setGoal(Nutrients(energy: 2000), from: yesterday)
        try log.quickAdd(Nutrients(energy: 500), slot: .breakfast, on: yesterday, now: now)
        func bank() -> Double? { data.diary(on: today, profile: Profile(), history: []).bank?.banked }
        XCTAssertEqual(bank(), 1500)
        data.setPreferences { $0.setPartial(true, day: yesterday) }
        XCTAssertEqual(bank(), 0)
        XCTAssertEqual(data.entries(on: yesterday).count, 1)
        XCTAssertNil(data.trends(on: today, days: 7).eaten[yesterday])
        data.setPreferences { $0.setPartial(false, day: yesterday) }
        XCTAssertEqual(bank(), 1500)
    }

    @MainActor
    func testReviewUsesSnapshotAndSavesAllOrNothing() throws {
        let container = try Persistence.makeContainer(inMemory: true)
        let log = FoodLog(context: container.mainContext)
        let food = Food(name: "Oats", nutrientsPerBase: Nutrients(energy: 400))
        let original = try log.log(food, amount: 60, measure: FoodMeasure(name: "scoop", amount: 30),
                                   slot: .breakfast, on: today.adding(days: -1), now: now)
        var row = RepeatPortion(original)
        XCTAssertEqual(row.result, original)
        row.amount = "0"
        XCTAssertNil(row.result)
        row.amount = "1"
        row.changeUnit(nil)
        let edited = try XCTUnwrap(row.result)
        XCTAssertEqual(edited.amount, 30)
        XCTAssertEqual(edited.nutrients.energy, 120)
        var invalid = original
        invalid.amount = -1
        XCTAssertThrowsError(try log.repeatEntries([edited, invalid], slot: nil, on: today, now: now))
        XCTAssertTrue(try log.entries(on: today).isEmpty)
        let saved = try XCTUnwrap(log.repeatEntries([edited], slot: .lunch, on: today, now: now).first)
        XCTAssertNotEqual(saved.id, original.id)
        XCTAssertEqual(saved.slot, .lunch)
        XCTAssertEqual(try log.entries(on: original.day), [original])
    }

    func testQuestionsUseRecordedSetsAndOriginalPlans() {
        let split = UUID()
        let workouts = (1...3).map { index -> LiftWorkout in
            let date = today.adding(days: -index).start()
            var row = exercise("Cable row")
            row.muscles = MuscleWork(main: [.back])
            row.sets = [LiftSet(reps: 8, load: 20, completedAt: date)]
            var workout = LiftWorkout(startedAt: date, endedAt: date.addingTimeInterval(45 * 60),
                                      exercises: [row], splitID: split, splitName: "Pull")
            workout.plannedMinutes = 30
            return workout
        }
        let answers = RecordAnswers(now: now, preferences: Preferences(), lifts: workouts, inputs: [])
        XCTAssertEqual(answers.results("When did I last train back?").first?.day, today.adding(days: -1))
        XCTAssertEqual(answers.results("What weight did I use for cable row?").first?.title, "Cable row")
        XCTAssertEqual(answers.overruns.first?.title, "Pull")
        XCTAssertNil(answers.breakWeek.first?.day)
        XCTAssertTrue(answers.breakWeek.first?.title.contains("No full week") == true)
    }

    func testSleepUsesFollowingNightAndRequiresMarkedRest() {
        var p = Preferences()
        var inputs: [DailyInputs] = []
        for index in 0..<7 {
            let wake = today.adding(days: -index)
            inputs.append(storedDay(wake, sleep: night(start: wake.start().addingTimeInterval(-3600), asleepHours: 8)))
            if index < 3 { p.choose(.rest, on: wake.adding(days: -1)) }
        }
        let answers = RecordAnswers(now: now, preferences: p, lifts: [], inputs: inputs)
        XCTAssertTrue(answers.sleepComparison[1].detail.contains("3 nights in"))
        XCTAssertTrue(answers.sleepComparison[0].detail.contains("0 nights in"))
    }

    @MainActor
    func testBusyDaysCountMealsOncePerDayAndRespectGentle() throws {
        let container = try Persistence.makeContainer(inMemory: true)
        let log = FoodLog(context: container.mainContext)
        let food = Food(name: "Rice", nutrientsPerBase: Nutrients(energy: 130))
        var p = Preferences()
        var entries: [FoodEntry] = []
        for offset in [0, 0, -1, -2, -56] {
            let date = today.adding(days: offset)
            if offset != -2 { p.choose(.busy, on: date) }
            let entry = try log.log(food, amount: 120, slot: .lunch, on: date, group: "Rice bowl", now: now)
            entries.append(entry)
        }
        let answers = RecordAnswers(now: now, preferences: p, lifts: [], inputs: [], food: entries)
        XCTAssertEqual(answers.busyMeals.first?.title, "Rice bowl")
        XCTAssertTrue(answers.busyMeals.first?.detail.contains("2 of 2") == true)
        p.setGentle(true, on: today)
        let quiet = RecordAnswers(now: now, preferences: p, lifts: [], inputs: [], food: entries, names: ["Rice"])
        XCTAssertTrue(quiet.busyMeals.isEmpty)
        XCTAssertTrue(quiet.results("rice").isEmpty)
        XCTAssertFalse(quiet.questions.contains(.meals))
    }

    func testSettingsSearchUsesEveryWord() {
        XCTAssertEqual(SettingsGroup.matching("face id"), [.privacy])
        XCTAssertEqual(SettingsGroup.matching("signing"), [.status])
        XCTAssertEqual(SettingsGroup.matching("gentle"), [.display])
        XCTAssertEqual(SettingsGroup.matching("weight"), [.units, .privacy, .reminders])
        XCTAssertEqual(SettingsGroup.matching(""), SettingsGroup.allCases)
    }
}
