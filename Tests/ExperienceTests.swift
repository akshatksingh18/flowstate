import SwiftData
import XCTest
@testable import FlowState

final class ExperienceTests: XCTestCase {
    private let day = Day(year: 2026, month: 12, day: 18)
    private let calendar = TestCalendar.utc

    func testPartialWeekComparesOnlyMatchingDays() {
        var pairs = (0..<7).map { index in
            TrendsModel.Pair(date: day.adding(days: index, calendar: calendar),
                             recent: index < 4 ? 400 : nil, previous: index == 0 ? nil : 500)
        }
        XCTAssertTrue(TrendsModel.pairedChange(pairs, metric: .steps, unit: "").contains("3 of 7"))
        pairs[0] = TrendsModel.Pair(date: day, recent: 400, previous: 500)
        XCTAssertEqual(TrendsModel.pairedChange(pairs, metric: .steps, unit: ""), "100 fewer steps a day across 4 matched days")
    }

    func testCoverageCountsEachDateOnceAndShowsGaps() {
        let earlier = day.adding(days: -2, calendar: calendar)
        let future = day.adding(days: 1, calendar: calendar)
        let coverage = SourceCoverage(end: day, days: 3, values: [day, future, earlier, day], calendar: calendar)
        XCTAssertEqual(coverage.available, [earlier, day])
        XCTAssertEqual(coverage.missing, [day.adding(days: -1, calendar: calendar)])
        XCTAssertTrue(SourceCoverage(end: day, days: 7, values: []).available.isEmpty)
    }

    func testOneTaskExpiresWithoutChangingTheOpeningPreference() throws {
        var prefs = Preferences()
        prefs.openingFocus = .train
        prefs.simplify(.meal, on: day)
        prefs.singleTaskDone = true
        let decoded = try JSONDecoder().decode(Preferences.self, from: JSONEncoder().encode(prefs))
        XCTAssertEqual(decoded.singleTask(on: day), .meal)
        XCTAssertNil(decoded.singleTask(on: day.adding(days: 1, calendar: calendar)))
        XCTAssertEqual(decoded.openingFocus, .train)
        prefs.simplify(.walk, on: day)
        XCTAssertNil(prefs.singleTaskDone)
        prefs.simplify(nil, on: day)
        XCTAssertNil(prefs.singleTask(on: day))
    }

    func testBodyPinRespectsQuietMode() {
        var prefs = Preferences()
        XCTAssertEqual(prefs.initialBodyView, .weight)
        prefs.bodyStart = .photos
        prefs.setQuiet(true)
        XCTAssertEqual(prefs.initialBodyView, .strength)
        prefs.bodyStart = .measures
        XCTAssertEqual(prefs.initialBodyView, .measures)
        prefs.bodyStart = .weight
        prefs.setQuiet(false)
        XCTAssertEqual(prefs.initialBodyView, .weight)
    }

    func testScheduledRunWinsOverCarriedLiftAndPreviewKeepsOriginal() throws {
        let plan = WeekPlan(liftDays: [4], runDays: [6])
        let scheduled = WeekPlanLine.statuses(plan, finished: [], history: [], treadmill: [],
                                             now: day.start(calendar: calendar), weekday: 2, calendar: calendar)
        XCTAssertTrue(try XCTUnwrap(scheduled.first { $0.kind == .lift }).carried)
        XCTAssertFalse(try XCTUnwrap(scheduled.first { $0.kind == .run }).carried)
        XCTAssertTrue(WeekPlan.runFirst(due: true, carried: false, liftDue: true))
        XCTAssertFalse(WeekPlan.runFirst(due: true, carried: true, liftDue: true))
        let preview = plan.movingLift(from: 4, to: 6)
        XCTAssertEqual(preview.conflicts, [6])
        XCTAssertEqual(preview.activity(on: 6), "Lift + run")
        XCTAssertEqual(preview.activity(on: 4), "Free")
        XCTAssertEqual(plan.liftDays, [4])
        XCTAssertEqual(plan.movingLift(from: 4, to: 8), plan)
    }

    @MainActor
    func testDraftSurvivesMidnightAndConsumesOnlyOnce() throws {
        let container = try Persistence.makeContainer(inMemory: true)
        let data = ScreenData(container: container, storeError: nil)
        let log = FoodLog(context: container.mainContext)
        let eggs = Food(name: "Eggs", unit: .piece, nutrientsPerBase: Nutrients(energy: 72))
        try log.save(eggs)
        let yesterday = Day(.now).adding(days: -1)
        let text = "2 eggs, mystery"
        let choices = data.foodChoices(on: yesterday, slot: .dinner)
        let partial = try XCTUnwrap(MealSentence.read(text, choices))
        XCTAssertFalse(partial.isReady)
        let draft = MealDraft(day: yesterday, slot: .dinner, text: text, reading: partial,
                              answers: [:], now: yesterday.start(calendar: .current))
        XCTAssertTrue(data.saveDraft(draft))
        let reloaded = ScreenData(container: container, storeError: nil)
        let saved = try XCTUnwrap(reloaded.mealDrafts().first)
        XCTAssertEqual(saved, draft)
        XCTAssertEqual(saved.answers[partial.items[0].id]?.amount, 2)
        XCTAssertEqual(saved.answers[partial.items[0].id]?.foodID, eggs.id)
        XCTAssertTrue(try log.entries(on: yesterday).isEmpty)
        var answers = saved.answers
        answers[try XCTUnwrap(partial.question).id] = .init(leftOut: true)
        let ready = try XCTUnwrap(MealSentence.read(saved.text, choices, answers: answers))
        XCTAssertThrowsError(try log.log(ready, slot: saved.slot, on: Day(.now), draft: saved))
        let updated = MealDraft(id: saved.id, day: saved.day, slot: saved.slot, text: saved.text,
                                reading: ready, answers: answers)
        XCTAssertTrue(reloaded.saveDraft(updated, replacing: saved))
        XCTAssertThrowsError(try log.log(ready, slot: saved.slot, on: yesterday, draft: saved))
        XCTAssertTrue(try log.entries(on: yesterday).isEmpty)
        let entries = try XCTUnwrap(reloaded.log(ready, slot: updated.slot, on: updated.day, draft: updated))
        XCTAssertEqual(entries.map(\.slot), [.dinner])
        XCTAssertEqual(entries.map(\.amount), [2])
        XCTAssertTrue(reloaded.mealDrafts().isEmpty)
        XCTAssertThrowsError(try log.log(ready, slot: updated.slot, on: updated.day, draft: updated))
        XCTAssertEqual(try log.entries(on: yesterday).count, 1)
        XCTAssertTrue(try log.entries(on: Day(.now)).isEmpty)
    }
}
