import SwiftData
import XCTest
@testable import FlowState

final class PersonalShortcutsTests: XCTestCase {
    private let today = Day(year: 2026, month: 12, day: 16)

    @MainActor
    func testUsualPortionsAreScopedAndNeedThreeDates() throws {
        let container = try Persistence.makeContainer(inMemory: true)
        let log = FoodLog(context: container.mainContext)
        let food = Food(name: "Yogurt", nutrientsPerBase: Nutrients(energy: 70))
        let entries = try [200, 210, 180, 450].enumerated().map { index, amount in
            try log.log(food, amount: Double(amount), slot: index == 3 ? .dinner : .breakfast,
                        on: today.adding(days: index - 4), now: today.start())
        }
        let result = FoodPicker.Portions.learn(entries, food: food, slot: .breakfast, through: today, preferences: Preferences())
        XCTAssertEqual(result?.usual, 200)
        XCTAssertEqual(result?.last, 180)
        XCTAssertNil(FoodPicker.Portions.learn(entries, food: food, slot: .dinner, through: today, preferences: Preferences()))
        var prefs = Preferences()
        prefs.setPartial(true, day: entries[0].day)
        XCTAssertNil(FoodPicker.Portions.learn(entries + entries, food: food, slot: .breakfast, through: today, preferences: prefs))
    }

    private var split: LiftSplit {
        LiftSplit(name: "Push", exercises: ["Chest press", "Cable fly", "Press"].map {
            LiftSplit.Exercise(name: $0, loadMode: .stack)
        })
    }

    private func logged(_ routine: LiftSplit, daysAgo: Int, minutes: Int = 60) -> LiftWorkout {
        let start = today.adding(days: -daysAgo).start()
        var session = LiftWorkout(split: routine, startedAt: start)
        session.endedAt = start.addingTimeInterval(Double(minutes * 60))
        for index in session.exercises.indices {
            session.exercises[index].sets = (1...3).map { LiftSet(reps: $0 + 5, load: 20, completedAt: start) }
        }
        return session
    }

    func testElapsedTimeRequiresComparableSessionsAndChangesTheActualPlan() {
        let routine = split
        var history = [58, 60, 65].enumerated().map { logged(routine, daysAgo: $0.offset + 1, minutes: $0.element) }
        let now = today.start()
        let timing = RoutineTiming(routine, finished: history, now: now)
        XCTAssertEqual(timing.minutes, 60)
        XCTAssertEqual(timing.typical, "Usually 58–65 min")
        let plan = LiftWorkout(split: routine, startedAt: now, minutes: 40, timing: timing)
        XCTAssertNotNil(plan.setsEach)
        XCTAssertLessThanOrEqual(plan.plannedMinutes ?? 999, 40)
        XCTAssertEqual(LiftPlan.fit(routine, from: now, by: now.addingTimeInterval(40 * 60), timing: timing), .shorter(40))
        history[0].setsEach = 2
        XCTAssertNil(RoutineTiming(routine, finished: history, now: now).typical)
        history[0].setsEach = nil
        history[0].exercises[0].sets = []
        XCTAssertNil(RoutineTiming(routine, finished: history, now: now).typical)
    }

    func testOnlyRepeatedCompletedSwapsLeadTheList() throws {
        let routine = split
        let workout = LiftWorkout(split: routine, startedAt: today.start())
        let exercise = try XCTUnwrap(workout.exercises.first)
        var prior = [1, 2].map { logged(routine, daysAgo: $0) }
        for index in prior.indices {
            prior[index].exercises[0].name = "Pec deck"
            prior[index].exercises[0].insteadOf = exercise.name
        }
        let first = LiftSwap.choices(for: exercise, in: workout, splits: [routine], finished: prior).first
        XCTAssertEqual(first?.exercise.name, "Pec deck")
        XCTAssertEqual(first?.preferred, true)
        prior[1].exercises[0].sets = []
        XCTAssertFalse(LiftSwap.choices(for: exercise, in: workout, splits: [], finished: prior).contains { $0.preferred })
    }

    func testOneWeeklyObservationAndDismissal() {
        let routine = split
        let prior = [7, 14, 21].map { logged(routine, daysAgo: $0) }
        var prefs = Preferences()
        func answers() -> RecordAnswers {
            RecordAnswers(now: today.start(), preferences: prefs, lifts: prior, inputs: [])
        }
        XCTAssertEqual(answers().observation?.weekday, WeekPlan.weekday(today))
        XCTAssertTrue(answers().brief.first?.detail.contains("1 lift session") == true)
        prefs.dismissedReviewWeek = today.weekStart(weekday: prefs.weekday)
        XCTAssertNil(answers().observation)
    }

    func testReportUsesOnlySelectedNumericFieldsAndClosedDays() {
        var options = HealthReport.Options()
        options.days = 7
        let day = today.adding(days: -1)
        let history = [storedDay(day, steps: 0), storedDay(today, steps: 98765)]
        var session = logged(split, daysAgo: 1)
        session.notes = "PRIVATE"
        session.splitName = "PRIVATE"
        let report = HealthReport(options: options, today: today, history: history, profile: Profile(),
                                  prefs: Preferences(), sessions: [session], food: [], readings: [])
        XCTAssertEqual(report.populated, 1)
        XCTAssertTrue(report.sections.notes.contains("1 day with selected data"))
        XCTAssertTrue(report.sections.tables.hasPrefix("metric,"))
        XCTAssertEqual(report.sections.notes + "\n\n" + report.sections.tables, report.text)
        XCTAssertTrue(report.text.contains("steps,1,0.00"))
        XCTAssertTrue(report.text.contains("lift_sets,1,9.00"))
        for secret in ["PRIVATE", day.key, session.id.uuidString, "98765", "weight_kg", "logged_kcal"] {
            XCTAssertFalse(report.text.contains(secret))
        }
        options.dates = true
        options.activity = false
        let changed = HealthReport(options: options, today: today, history: history, profile: Profile(),
                                   prefs: Preferences(), sessions: [], food: [], readings: [])
        XCTAssertTrue(changed.text.contains(day.key))
        XCTAssertFalse(changed.text.contains("steps"))
        XCTAssertEqual(changed.populated, 0)
    }

    @MainActor
    func testPartialAndIncompleteIntakeNeverBecomeFullTotals() throws {
        let container = try Persistence.makeContainer(inMemory: true)
        let log = FoodLog(context: container.mainContext)
        let food = Food(name: "PRIVATE", nutrientsPerBase: Nutrients(energy: 100))
        let entries = try [1, 2].map { try log.log(food, amount: Double($0 * 100), slot: .lunch,
                                                 on: today.adding(days: -$0), now: today.start()) }
        var prefs = Preferences()
        prefs.setPartial(true, day: entries[1].day)
        var options = HealthReport.Options()
        options.nutrition = true
        let report = HealthReport(options: options, today: today, history: [], profile: Profile(), prefs: prefs,
                                  sessions: [], food: entries, readings: [])
        XCTAssertTrue(report.text.contains("logged_kcal,1,100.00"))
        XCTAssertTrue(report.text.contains("protein_g,0,NA"))
        XCTAssertFalse(report.text.contains("PRIVATE"))
    }

    func testSupportAndStatusStayQuiet() {
        for category in [PersonalNote.Category.companion, .activity] {
            XCTAssertFalse(PersonalNote(category, day: today, text: "Private").inReplay)
        }
        XCTAssertNil(SettingsModel.intervention(backupFailed: false, signingDays: 2))
        XCTAssertNotNil(SettingsModel.intervention(backupFailed: false, signingDays: 1))
        XCTAssertNotNil(SettingsModel.intervention(backupFailed: true, signingDays: nil))
        XCTAssertEqual(SettingsModel.recency(nil, today: today), "No records available")
        XCTAssertEqual(SettingsGroup.matching("export health trends"), [.backup])
    }
}
