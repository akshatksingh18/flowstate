import SwiftData
import XCTest
@testable import FlowState

/// The demo launch seeds every page with enough synthetic data to score and chart, and stays off
/// unless the launch argument asks for it.
@MainActor
final class DemoDataTests: XCTestCase {
    private let calendar = TestCalendar.utc
    private let now = TestCalendar.date(2026, 11, 29, 15)
    private var today: Day { Day(now, calendar: calendar) }

    func testOffWithoutTheLaunchArgument() {
        XCTAssertFalse(DemoMode.isOn)
        XCTAssertNil(DemoMode.tab)
        XCTAssertFalse(DemoMode.opensLifts)
        XCTAssertNil(DemoMode.page)
        XCTAssertNil(DemoMode.scroll)
        XCTAssertFalse(DemoMode.isEmpty)
        var plain = Preferences()
        plain.liftDays = [2, 4, 6]
        plain.runDays = [3, 7]
        XCTAssertEqual(DemoMode.preferences, plain)
    }

    func testScrollTakesTheEndPointsOrAMarker() {
        XCTAssertEqual(DemoMode.parseScroll("end"), .end)
        XCTAssertEqual(DemoMode.parseScroll("640"), .points(640))
        XCTAssertEqual(DemoMode.parseScroll("burned"), .marker("burned"))
    }

    func testLearnedCaloriesAgreeWithTheWatchDays() throws {
        let container = try DemoData.makeContainer(today: today, now: now, calendar: calendar)
        let history = try SummaryStore(context: container.mainContext).recent(limit: ScoreHistory.span)
        let data = ScreenData(container: container, storeError: nil)
        let diary = data.diary(on: today.adding(days: -1, calendar: calendar), profile: DemoMode.profile, history: history, calendar: calendar)
        let offset = try XCTUnwrap(diary.energy?.value?.offset)
        XCTAssertLessThan(abs(offset), 250, "the demo's match to its weight should stay small")
    }

    func testStartSessionLogsTwoSets() throws {
        let container = try DemoData.makeContainer(today: today, now: now, calendar: calendar)
        try DemoData.startSession(container.mainContext, now: now)
        let active = try XCTUnwrap(LiftLog(context: container.mainContext).active())
        XCTAssertEqual(active.setCount, 2)
        XCTAssertFalse(active.exercises.isEmpty)
    }

    func testSwapDemoHasAnUnstartedExerciseWithAlternatives() throws {
        let container = try DemoData.makeContainer(today: today, now: now, calendar: calendar)
        try DemoData.startSession(container.mainContext, now: now)
        let lifts = ScreenData(container: container, storeError: nil).lifts()
        let active = try XCTUnwrap(lifts.active)
        let exercise = try XCTUnwrap(active.exercises.first { $0.name == "Incline dumbbell press" })
        XCTAssertTrue(exercise.sets.isEmpty)
        let choices = LiftSwap.choices(for: exercise, in: active, splits: lifts.splits, finished: lifts.finished)
        XCTAssertTrue(choices.contains { $0.exercise.name == "Cable fly" })
    }

    func testFinishSessionIsDoneToday() throws {
        let container = try DemoData.makeContainer(today: today, now: now, calendar: calendar)
        try DemoData.finishSession(container.mainContext, now: now)
        let newest = try XCTUnwrap(LiftLog(context: container.mainContext).finished().first)
        XCTAssertEqual(Day(newest.startedAt, calendar: calendar), today)
        XCTAssertEqual(newest.setCount, 12)
    }

    /// Today rebuilds on the main thread after every sync; with 120 demo days (each a day of
    /// heart-rate minutes) it must stay well under a second. Prints the time for the build log.
    func testTodayRebuildsQuicklyOnAFullHistory() throws {
        let container = try DemoData.makeContainer(today: today, now: now, calendar: calendar)
        let days = try SummaryStore(context: container.mainContext).recent(limit: ScoreHistory.span)
        let start = Date()
        let model = TodayModel.make(history: days, profile: DemoMode.profile, day: today, now: now, sleepTarget: 8 * 3_600,
                                    food: .empty, calendar: calendar)
        let seconds = Date().timeIntervalSince(start)
        print("Today rebuild on \(days.count) days: \(Int(seconds * 1_000)) ms")
        XCTAssertTrue(model.hasScores)
        XCTAssertTrue(model.hasHistory)
        XCTAssertTrue(model.weeks.allSatisfy { $0.values.count >= 6 })
        XCTAssertLessThan(seconds, 1)
    }

    /// Recovery's page names the fixed band Medium, so it can't be read as Today's usual range.
    func testRecoveryNamesItsBandMedium() throws {
        let container = try DemoData.makeContainer(today: today, now: now, calendar: calendar)
        let days = try SummaryStore(context: container.mainContext).recent(limit: ScoreHistory.span)
        let explanation = RecoveryModel.make(history: days, day: today, calendar: calendar).explanation
        XCTAssertTrue(explanation.contains("Medium is 38–62."), explanation)
        XCTAssertFalse(explanation.contains("normal range"), explanation)
    }

    /// CI's screenshot script waits for the file: written once nothing has run for the quiet time,
    /// never while a push or scroll is running, and never outside demo mode.
    func testReadyWaitsForPushesAndScrollsToSettle() async throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("demo-ready-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: file) }
        await DemoReady().watch(isOn: false, file: file, quiet: 0)
        XCTAssertFalse(FileManager.default.fileExists(atPath: file.path))

        let ready = DemoReady()
        ready.begin()
        let watching = Task { await ready.watch(isOn: true, file: file, quiet: 0.3) }
        try await Task.sleep(for: .milliseconds(800))
        XCTAssertFalse(FileManager.default.fileExists(atPath: file.path))
        XCTAssertEqual(ready.running, 1)
        ready.end()
        await watching.value
        XCTAssertTrue(String(decoding: try Data(contentsOf: file), as: UTF8.self).hasPrefix("seed ?s, settle "))
        XCTAssertEqual(ready.running, 0)
        ready.end()
        XCTAssertEqual(ready.running, 0)
    }

    func testSeedScoresEveryDayAndStopsAtNow() throws {
        let container = try DemoData.makeContainer(today: today, now: now, calendar: calendar)
        let days = try SummaryStore(context: container.mainContext).recent(limit: ScoreHistory.span)
        XCTAssertEqual(days.count, DemoData.days)
        let history = ScoreHistory(days, calendar: calendar)
        XCTAssertNotNil(Recovery.compute(today, history: history).value)
        XCTAssertNotNil(Strain.compute(today.adding(days: -1, calendar: calendar), history: history, profile: DemoMode.profile).value)

        for night in days.compactMap(\.sleep) {
            let phases = try XCTUnwrap(night.phases)
            XCTAssertEqual(try XCTUnwrap(phases.last).end.timeIntervalSince(night.end), 0, accuracy: 1)
            XCTAssertEqual(phases.filter { $0.stage == .awake }.count, night.interruptions)
        }
        let todays = try XCTUnwrap(days.first)
        XCTAssertEqual(todays.day, today)
        XCTAssertTrue(todays.wakingHeartRate.allSatisfy { $0.minute < 15 * 60 })
        XCTAssertEqual(todays.moods?.map(\.feeling), [.pleasant], "this morning's moment; tonight's mood not yet")
        XCTAssertEqual(days.filter { $0.moods?.contains(where: \.isLow) == true }.count, DemoData.days / 5, "Low mood has nights to compare")
        XCTAssertTrue(days.allSatisfy { $0.mindfulMinutes != nil }, "every demo day was read for mindful sessions")
        XCTAssertTrue(days.contains { ($0.mindfulMinutes ?? 0) > 0 && ($0.mindfulMinutes ?? 0) < AutoTags.mindfulMinimum },
                      "a one-minute Breathe stays under Mindful's line")
        XCTAssertEqual(todays.heartAlerts?.map(\.kind), [.low], "last night's low heart rate alert shows on today's Recovery")
        XCTAssertEqual(days.flatMap { $0.heartAlerts ?? [] }.count, 2, "most days have none")
        let workouts = days.flatMap(\.workouts)
        XCTAssertTrue(workouts.contains(where: \.isRun))
        XCTAssertTrue(workouts.contains { !$0.isRun })
    }

    /// A demo launch never reads Health, so its runs bring their own samples.
    func testRunSamplesFillTheWorkoutPage() throws {
        let container = try DemoData.makeContainer(today: today, now: now, calendar: calendar)
        let days = try SummaryStore(context: container.mainContext).recent(limit: ScoreHistory.span)
        let ref = try XCTUnwrap(DemoData.newestRun(days))
        XCTAssertEqual(ref.day, today.adding(days: -4, calendar: calendar))
        let record = try XCTUnwrap(days.first { $0.day == ref.day }?.workouts.first(where: ref.matches))
        let detail = DemoData.detail(record)
        XCTAssertEqual(try XCTUnwrap(detail.distance.last?.metres), try XCTUnwrap(record.distance), accuracy: 0.01)
        XCTAssertTrue(zip(detail.distance, detail.distance.dropFirst()).allSatisfy { $0.metres < $1.metres })
        XCTAssertNotNil(WorkoutProgress.bestEffort(detail.distance, metres: WorkoutsModel.effortMetres))
        XCTAssertFalse(detail.route.isEmpty)

        let model = WorkoutsModel.make(history: days, profile: DemoMode.profile, today: today, weekday: 2, calendar: calendar)
        XCTAssertNotNil(model.paceTrend)
        XCTAssertNotNil(model.bests.longestRun)
        let lift = try XCTUnwrap(days.flatMap(\.workouts).first { !$0.isRun })
        XCTAssertTrue(DemoData.detail(lift).distance.isEmpty)
        XCTAssertNil(DemoData.newestRun([]))
    }

    func testSeedFillsFoodBodyAndLifts() throws {
        let container = try DemoData.makeContainer(today: today, now: now, calendar: calendar)
        let context = container.mainContext
        let food = FoodLog(context: context, calendar: calendar)
        // Breakfast and lunch today, each with a coffee; a whole day yesterday, with a late coffee and
        // snack for the tags.
        XCTAssertEqual(try food.entries(on: today).count, 6)
        XCTAssertEqual(try food.entries(on: today.adding(days: -1, calendar: calendar)).count, 12)
        XCTAssertEqual(try food.goal(on: today)?.targets.energy, 2_700)
        XCTAssertEqual(try food.meals().map(\.name).sorted(), ["Chicken bowl", "Salmon and rice"])
        let recipes = try RecipeLog(context: context).recipes()
        XCTAssertEqual(recipes.map(\.name), ["Chili"])
        let pots = Pot.all(recipes, foods: try food.foods(), entries: [], now: now, calendar: calendar)
        XCTAssertEqual(pots.map(\.left), [3])

        let body = BodyLog(context: context, calendar: calendar)
        XCTAssertEqual(try body.readings().count, 45)
        XCTAssertEqual(try HealthWeightStore(context: context).all().map(\.source), Array(repeating: "Smart scale", count: 7))
        // The scale weighs on the days between your own weigh-ins, never the same day.
        let own = Set(try body.readings().map(\.day))
        XCTAssertTrue(try HealthWeightStore(context: context).all().allSatisfy { !own.contains(Day($0.measuredAt, calendar: calendar)) })
        XCTAssertEqual(try body.measurements().count, 3)
        XCTAssertEqual(try body.phases().first?.phase, .cut)

        let lifts = LiftLog(context: context)
        XCTAssertEqual(try lifts.splits().map(\.name).sorted(), ["Pull", "Push"])
        let sessions = try lifts.finished()
        XCTAssertEqual(sessions.count, 14)
        // Older push days add two chest exercises of two sets each, for the swap sheet.
        XCTAssertTrue(sessions.allSatisfy { [12, 16].contains($0.setCount) && $0.endedAt.map { $0 < now } == true })
        XCTAssertTrue(sessions.contains { $0.exercises.contains { $0.name == "Machine chest press" } })
        XCTAssertEqual(try lifts.notes()[LiftName.key("Bench press")], "Bench at 3, grip one finger out from the rings")
        XCTAssertNil(try lifts.active())
    }
}
