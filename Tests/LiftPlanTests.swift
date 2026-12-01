import SwiftData
import XCTest
@testable import FlowState

final class LiftPlanTests: XCTestCase {
    private let now = TestCalendar.date(2026, 11, 28, 18)
    private let us = Locale(identifier: "en_US")

    private func days(_ count: Double) -> Date { now.addingTimeInterval(-count * 86_400) }

    private func split(_ name: String, position: Int? = nil, created: Double = 30, exercises: [LiftSplit.Exercise] = []) -> LiftSplit {
        LiftSplit(name: name, exercises: exercises, createdAt: days(created), position: position)
    }

    private func session(_ split: LiftSplit?, at date: Date, sets: Int = 1, name: String = "Bench press") -> LiftWorkout {
        let lifts = (0..<sets).map { _ in LiftSet(reps: 8, load: 60, completedAt: date) }
        return LiftWorkout(startedAt: date, endedAt: date.addingTimeInterval(3_600),
                           exercises: [LiftExercise(name: name, loadMode: .platesPerSide, unit: .kg, sets: lifts)],
                           splitID: split?.id, splitName: split?.name)
    }

    private func exercise(_ sets: [(Double, Int)], source: UUID? = nil) -> LiftExercise {
        LiftExercise(name: "Bench press", loadMode: .platesPerSide, unit: .kg,
                     sets: sets.map { LiftSet(reps: $0.1, load: $0.0, completedAt: now) }, splitExerciseID: source)
    }

    // MARK: Rotation

    func testOrderIsByPositionThenCreation() {
        let legs = split("Legs", created: 10), push = split("Push", position: 0), pull = split("Pull", position: 1),
            upper = split("Upper", created: 5)
        XCTAssertEqual(LiftPlan.ordered([legs, upper, pull, push]).map(\.name), ["Push", "Pull", "Legs", "Upper"])
    }

    func testNextComesAfterTheLastDoneAndWrapsRound() {
        let push = split("Push", position: 0), pull = split("Pull", position: 1), legs = split("Legs", position: 2)
        let order = [push, pull, legs]
        XCTAssertEqual(LiftPlan.next(order, finished: [])?.name, "Push")
        XCTAssertEqual(LiftPlan.next(order, finished: [session(push, at: days(3)), session(pull, at: days(1))])?.name, "Legs")
        XCTAssertEqual(LiftPlan.next(order, finished: [session(legs, at: days(1))])?.name, "Push")
        // An empty session or one from a deleted workout doesn't move the rotation.
        let gone = split("Gone")
        XCTAssertEqual(LiftPlan.next(order, finished: [session(pull, at: days(2)), session(nil, at: days(1)), session(gone, at: days(0.5))])?.name,
                       "Legs")
        XCTAssertNil(LiftPlan.next([], finished: []))
        XCTAssertEqual(LiftPlan.lastDone(pull, finished: [session(pull, at: days(5)), session(pull, at: days(2))])?.startedAt, days(2))
    }

    func testMinutesCountEachSetAndItsRest() {
        let plan = split("Push", exercises: [
            LiftSplit.Exercise(name: "Bench press", loadMode: .platesPerSide),
            LiftSplit.Exercise(name: "Fly", loadMode: .stack, targetSets: 2, restSeconds: 60),
        ])
        // 3 × (40 + 150) + 2 × (40 + 60) = 770 s.
        XCTAssertEqual(LiftPlan.minutes(plan), 13)
        XCTAssertEqual(LiftPlan.minutes(split("Empty")), 1)
    }

    // MARK: Session

    func testPlannedSetsAndRestComeFromTheSplit() {
        let source = LiftSplit.Exercise(name: "Bench press", loadMode: .platesPerSide, targetSets: 4, restSeconds: 120)
        let plan = split("Push", exercises: [source])
        let linked = exercise([], source: source.id)
        XCTAssertEqual(LiftPlan.plannedSets(linked, in: plan, last: nil), 4)
        XCTAssertEqual(LiftPlan.rest(linked, in: plan), 120)
        XCTAssertEqual(LiftPlan.plannedSets(exercise(Array(repeating: (60, 8), count: 5), source: source.id), in: plan, last: nil), 5)
        XCTAssertEqual(LiftPlan.plannedSets(exercise([]), in: nil, last: exercise([(60, 8), (60, 8)])), 2)
        XCTAssertEqual(LiftPlan.plannedSets(exercise([]), in: nil, last: nil), LiftSplit.defaultSets)
        XCTAssertEqual(LiftPlan.rest(exercise([]), in: nil), LiftSplit.defaultRest)
    }

    func testSuggestionRepeatsTheSetBeforeThenLastTime() {
        let last = exercise([(75, 8), (75, 7)])
        XCTAssertEqual(LiftPlan.suggestion(exercise([(77.5, 8)]), last: last).map { [$0.load, Double($0.reps)] }, [77.5, 8])
        XCTAssertEqual(LiftPlan.suggestion(exercise([]), last: last).map { [$0.load, Double($0.reps)] }, [75, 8])
        let past = LiftPlan.suggestion(exercise([]), last: exercise([(70, 10)]))
        XCTAssertEqual(past?.load, 70)
        XCTAssertNil(LiftPlan.suggestion(exercise([]), last: nil))
    }

    func testRestLeftNeverGoesBelowZero() {
        XCTAssertEqual(LiftPlan.restLeft(endsAt: now.addingTimeInterval(90), now: now), 90)
        XCTAssertEqual(LiftPlan.restLeft(endsAt: now.addingTimeInterval(-5), now: now), 0)
        XCTAssertEqual(LiftPlan.restLeft(endsAt: nil, now: now), 0)
    }

    func testPreviewDropsEmptyExercisesAndEndsNow() {
        var workout = LiftWorkout(startedAt: days(0.05))
        workout.exercises = [exercise([(60, 8)]), exercise([])]
        let preview = LiftPlan.preview(workout, at: now)
        XCTAssertEqual(preview.exercises.count, 1)
        XCTAssertEqual(preview.endedAt, now)
        XCTAssertTrue(workout.isActive)
    }

    // MARK: Week and history

    func testWeekCountsAgainstTheSameDaysLastWeek() {
        // Saturday 28 November; the week starts on Monday 23.
        let finished = [
            session(nil, at: TestCalendar.date(2026, 11, 24, 18), sets: 3),
            session(nil, at: TestCalendar.date(2026, 11, 27, 18), sets: 2),
            session(nil, at: TestCalendar.date(2026, 11, 17, 18), sets: 4),
            session(nil, at: TestCalendar.date(2026, 11, 21, 20), sets: 6),
            session(nil, at: TestCalendar.date(2026, 11, 22, 10), sets: 1),
        ]
        let week = LiftPlan.week(finished, splits: 4, now: now, weekday: 2, calendar: TestCalendar.utc)
        XCTAssertEqual(week, LiftPlan.Week(sessions: 2, sets: 5, lastWeekSets: 4, target: 4))
    }

    func testDoneBeforeIsOnePerSetupNewestFirst() {
        let older = session(nil, at: days(5), name: "Lateral raise")
        var newer = session(nil, at: days(1), name: "Lateral raise")
        newer.exercises.append(LiftExercise(name: "lateral raise ", loadMode: .platesPerSide, unit: .kg))
        newer.exercises.append(LiftExercise(name: "Lateral raise", loadMode: .stack, unit: .kg, equipmentNote: "cable"))
        let plan = split("Push", exercises: [LiftSplit.Exercise(name: "Bench press", loadMode: .platesPerSide)])
        let found = LiftPlan.doneBefore([older, newer], splits: [plan])
        XCTAssertEqual(found.map(\.name), ["Lateral raise", "Lateral raise", "Bench press"])
        XCTAssertEqual(found.map(\.loadMode), [.platesPerSide, .stack, .platesPerSide])
    }

    func testVerdictWords() {
        func versus(_ compared: Int, better: Int = 0, worse: Int = 0, incomparable: Int = 0, reps: Int = 0) -> LiftProgress.VersusLast {
            LiftProgress.VersusLast(compared: compared, better: better, worse: worse, incomparable: incomparable, repChange: reps, extraSets: 0)
        }
        XCTAssertEqual(LiftPlan.verdictLabel(versus(2, incomparable: 2)), "not comparable")
        XCTAssertEqual(LiftPlan.verdictLabel(versus(3, better: 1, worse: 1)), "mixed")
        XCTAssertEqual(LiftPlan.verdictLabel(versus(3, better: 2)), "better")
        XCTAssertEqual(LiftPlan.verdictLabel(versus(3, worse: 1, reps: -1)), "fewer reps")
        XCTAssertEqual(LiftPlan.verdictLabel(versus(3, worse: 1)), "lower")
        XCTAssertEqual(LiftPlan.verdictLabel(versus(3)), "same")
    }

    // MARK: Steps and plates

    func testStepsFollowTheUnitAndStopAtTheBottom() {
        XCTAssertEqual(LiftPlan.stepped(load: 85, unit: .lb, up: true), 90)
        XCTAssertEqual(LiftPlan.stepped(load: 60, unit: .kg, up: false), 57.5)
        XCTAssertEqual(LiftPlan.stepped(load: 2.5, unit: .lb, up: false), 0)
        XCTAssertEqual(LiftPlan.stepped(reps: 8, up: false), 7)
        XCTAssertEqual(LiftPlan.stepped(reps: 1, up: false), 1)
        XCTAssertEqual(LiftPlan.stepped(reps: 0, up: true), 1)
    }

    func testPlatesMakeOneSide() {
        func stack(_ size: Double, _ count: Int = 1) -> LiftPlates.Stack { LiftPlates.Stack(size: size, count: count) }
        let plain = LiftPlates.plates(102.5, unit: .lb)
        XCTAssertEqual(plain.stacks, [stack(45, 2), stack(10), stack(2.5)])
        XCTAssertEqual(plain.left, 0)
        let kilos = LiftPlates.plates(26.25, unit: .kg)
        XCTAssertEqual(kilos.stacks, [stack(25), stack(1.25)])
        XCTAssertEqual(LiftPlates.plates(46, unit: .lb).left, 1)

        XCTAssertEqual(LiftPlates.side(load: 85, mode: .platesPerSide, unit: .lb), 85)
        XCTAssertEqual(LiftPlates.side(load: 135, mode: .total, unit: .lb), 45)
        XCTAssertNil(LiftPlates.side(load: 40, mode: .total, unit: .lb))
        for mode in [LoadMode.perHand, .stack, .addedWeight, .weightLoaded] {
            XCTAssertNil(LiftPlates.side(load: 50, mode: mode, unit: .lb))
        }
    }

    func testPlatesWording() {
        func text(_ load: Double, _ mode: LoadMode, _ unit: LoadUnit = .lb) -> String? {
            LiftText.plates(load: load, mode: mode, unit: unit, locale: us)
        }
        XCTAssertEqual(text(85, .platesPerSide), "Each side: 45 + 35 + 5")
        XCTAssertEqual(text(92.5, .platesPerSide), "Each side: 2 × 45 + 2.5")
        XCTAssertEqual(text(46, .platesPerSide), "Each side: 45, and 1 lb that no plate makes")
        XCTAssertEqual(text(1, .platesPerSide), "Each side: 1 lb that no plate makes")
        XCTAssertEqual(text(0, .platesPerSide), "Just the bar")
        XCTAssertEqual(text(60, .total, .kg), "Each side: 20 (20 kg bar)")
        XCTAssertEqual(text(45, .total), "Just the bar, 45 lb")
        XCTAssertNil(text(50, .perHand))
    }

    // MARK: Wording

    func testLiftWording() {
        XCTAssertEqual(LoadMode.allCases.map(LiftText.mode),
                       ["Plates per side", "Per hand", "Stack", "Added weight", "Plate-loaded", "Total"])
        XCTAssertEqual(LiftText.load(77.5, locale: us), "77.5")
        XCTAssertEqual(LiftText.load(80, locale: us), "80")
        XCTAssertEqual(LiftText.load(1.25, locale: us), "1.25")
        XCTAssertEqual(LiftText.set(load: 0, reps: 12, mode: .addedWeight, locale: us), "BW × 12")
        XCTAssertEqual(LiftText.set(load: 0, reps: 12, mode: .stack, locale: us), "0 × 12")
        XCTAssertEqual(LiftText.rest(150), "2:30")
        XCTAssertEqual(LiftText.rest(45), "0:45")
        XCTAssertEqual(LiftText.detail(LiftSplit.Exercise(name: "Fly", loadMode: .stack, equipmentNote: "cable", targetSets: 1, restSeconds: 60)),
                       "Stack · cable · 1 set · rest 1:00")
        XCTAssertEqual(LiftText.minutes(from: now, to: now.addingTimeInterval(20)), 1)
        XCTAssertEqual(LiftText.minutes(from: now, to: now.addingTimeInterval(52 * 60)), 52)
        XCTAssertEqual("today".capitalizedFirst, "Today")
    }

    func testWhenReadsTodayYesterdayWeekdayThenDate() {
        let calendar = TestCalendar.utc
        XCTAssertEqual(LiftText.when(TestCalendar.date(2026, 11, 28, 7), now: now, calendar: calendar, locale: us), "today")
        XCTAssertEqual(LiftText.when(TestCalendar.date(2026, 11, 27, 23), now: now, calendar: calendar, locale: us), "yesterday")
        XCTAssertEqual(LiftText.when(TestCalendar.date(2026, 11, 23, 9), now: now, calendar: calendar, locale: us), "Monday")
        XCTAssertEqual(LiftText.when(TestCalendar.date(2026, 11, 3, 9), now: now, calendar: calendar, locale: us), "Nov 3")
    }

    // MARK: Screen data

    @MainActor
    func testChangesApplyToTheStoredSessionNotAStaleCopy() throws {
        let data = ScreenData(container: try Persistence.makeContainer(inMemory: true), storeError: nil)
        XCTAssertTrue(data.startLift(nil))
        let stale = try XCTUnwrap(data.lifts().active)
        var exerciseID = UUID()
        XCTAssertTrue(data.changeLift(stale, "Adding") { exerciseID = try $0.addExercise("Bench press", loadMode: .platesPerSide) })
        let current = try XCTUnwrap(data.lifts().active)
        XCTAssertTrue(data.changeLift(current, "Logging") { _ = try $0.addSet(to: exerciseID, reps: 8, load: 60, at: .now) })
        // The screen still holds the copy from before the first set.
        XCTAssertTrue(data.changeLift(current, "Logging") { _ = try $0.addSet(to: exerciseID, reps: 8, load: 60, at: .now) })
        XCTAssertEqual(data.lifts().active?.setCount, 2)

        let finished = try XCTUnwrap(data.finishLift(current))
        XCTAssertEqual(finished.setCount, 2)
        let healthID = UUID()
        XCTAssertTrue(data.changeLift(finished, "Linking") { $0.healthWorkoutID = healthID })
        XCTAssertEqual(data.lifts().finished.first?.healthWorkoutID, healthID)
        XCTAssertNil(data.error)
    }
}
