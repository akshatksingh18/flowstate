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

    // MARK: Sets left

    func testTheSetsLeftAreLoggedAsShownAtOnce() throws {
        XCTAssertNil(LiftPlan.setsLeftTitle(1), "Log set does one")
        XCTAssertNil(LiftPlan.setsLeftTitle(0))
        XCTAssertEqual(LiftPlan.setsLeftTitle(3), "Log the 3 sets left as shown")
        var workout = LiftWorkout(startedAt: now, exercises: [exercise([(60, 8)])])
        let id = try XCTUnwrap(workout.exercises.first?.id)
        let logged = try LiftPlan.logSetsLeft(&workout, exerciseID: id, count: 2, reps: 8, load: 62.5, at: now)
        XCTAssertEqual(logged.count, 2)
        let sets = try XCTUnwrap(workout.exercises.first?.working)
        XCTAssertEqual(sets.map(\.load), [60, 62.5, 62.5])
        XCTAssertEqual(sets.map(\.reps), [8, 8, 8])
        XCTAssertTrue(try LiftPlan.logSetsLeft(&workout, exerciseID: id, count: 0, reps: 8, load: 60, at: now).isEmpty)
        XCTAssertThrowsError(try LiftPlan.logSetsLeft(&workout, exerciseID: id, count: 2, reps: 0, load: 60, at: now),
                             "zero reps is refused like any set")
        workout.endedAt = now.addingTimeInterval(3_600)
        XCTAssertThrowsError(try LiftPlan.logSetsLeft(&workout, exerciseID: id, count: 1, reps: 8, load: 60, at: now),
                             "a finished session takes no sets")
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
        // Past its end the rest counts up, for up to 15 minutes.
        XCTAssertNil(LiftPlan.restOver(endsAt: now.addingTimeInterval(1), now: now))
        XCTAssertEqual(LiftPlan.restOver(endsAt: now, now: now), 0)
        XCTAssertEqual(LiftPlan.restOver(endsAt: now.addingTimeInterval(-25), now: now), 25)
        XCTAssertEqual(LiftPlan.restOver(endsAt: now.addingTimeInterval(-900), now: now), 900)
        XCTAssertNil(LiftPlan.restOver(endsAt: now.addingTimeInterval(-901), now: now))
        XCTAssertNil(LiftPlan.restOver(endsAt: nil, now: now))

        let more = LiftPlan.movedRest(ends: now.addingTimeInterval(20), length: 90, by: 15, now: now)
        XCTAssertEqual(more?.ends, now.addingTimeInterval(35))
        XCTAssertEqual(more?.length, 105)
        XCTAssertEqual(LiftPlan.movedRest(ends: now.addingTimeInterval(20), length: 10, by: -15, now: now)?.length, 1)
        XCTAssertNil(LiftPlan.movedRest(ends: now.addingTimeInterval(15), length: 90, by: -15, now: now), "nothing left ends it")
        XCTAssertEqual(LiftPlan.movedRest(ends: now.addingTimeInterval(-60), length: 90, by: 15, now: now)?.ends,
                       now.addingTimeInterval(15), "more rest after it ran out counts from now")
        XCTAssertEqual(LiftText.over(25), "+0:25")
        XCTAssertEqual(LiftText.spoken(150), "2 minutes 30 seconds")
        XCTAssertEqual(LiftText.spoken(60), "1 minute")
        XCTAssertEqual(LiftText.spoken(0), "0 seconds")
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
        XCTAssertEqual(LiftGear().stepped(85, up: true, mode: .platesPerSide, unit: .lb), 90)
        XCTAssertEqual(LiftGear().stepped(60, up: false, mode: .platesPerSide, unit: .kg), 57.5)
        XCTAssertEqual(LiftGear().stepped(2.5, up: false, mode: .platesPerSide, unit: .lb), 0)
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
                       ["Plates per side", "Per hand", "Stack", "Added weight", "Plate-loaded", "Total", "Timed hold"])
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

    // MARK: Drop sets, supersets and rest

    func testSmallLiftsRestNinetySecondsUnlessSetOtherwise() {
        XCTAssertEqual(LiftSplit.Exercise(name: "Lateral raise", loadMode: .perHand).rest, LiftSplit.smallRest)
        XCTAssertEqual(LiftSplit.Exercise(name: "Hammer curl", loadMode: .perHand).rest, 90)
        XCTAssertEqual(LiftSplit.Exercise(name: "Bench press", loadMode: .platesPerSide).rest, LiftSplit.defaultRest)
        // A helper makes it a compound lift: the overhead press works the triceps too.
        XCTAssertEqual(LiftSplit.Exercise(name: "Overhead press", loadMode: .total).rest, 150)
        XCTAssertEqual(LiftSplit.Exercise(name: "Lateral raise", loadMode: .perHand, restSeconds: 60).rest, 60)
        XCTAssertEqual(LiftSplit.Exercise(name: "Mystery", loadMode: .stack, muscles: MuscleWork(main: [.calves])).rest, 90)
        XCTAssertEqual(LiftSplit.Exercise(name: "Mystery", loadMode: .stack).rest, 150)
        let raise = LiftExercise(name: "Lateral raise", loadMode: .perHand)
        XCTAssertEqual(LiftPlan.rest(raise, in: nil), 90)
    }

    func testDropLoadIsAboutAFifthLighterOnTheUnitsSteps() {
        XCTAssertEqual(LiftPlan.dropLoad(from: 100, unit: .lb), 80)
        XCTAssertEqual(LiftPlan.dropLoad(from: 20, unit: .lb), 15)
        XCTAssertEqual(LiftPlan.dropLoad(from: 62.5, unit: .kg), 50)
        XCTAssertEqual(LiftPlan.dropLoad(from: 5, unit: .lb), 0)
        XCTAssertEqual(LiftPlan.dropLoad(from: 0, unit: .kg), 0)
    }

    func testDropSetsCountForTheWeekButAreNeverCompared() throws {
        var workout = LiftWorkout(startedAt: now)
        let id = try workout.addExercise("Lateral raise", loadMode: .perHand)
        try workout.addSet(to: id, reps: 12, load: 20, at: now)
        let drop = try workout.addSet(to: id, reps: 10, load: 15, at: now.addingTimeInterval(20), drop: true)
        try workout.addSet(to: id, reps: 12, load: 20, at: now.addingTimeInterval(120))
        let exercise = try XCTUnwrap(workout.exercises.first)
        XCTAssertEqual(exercise.working.map(\.load), [20, 20])
        XCTAssertEqual(exercise.drops.map(\.id), [drop.id])
        XCTAssertEqual(workout.setCount, 3)
        XCTAssertEqual(LiftText.number(drop, in: exercise), "D")
        XCTAssertEqual(exercise.sets.filter { !$0.isDrop }.map { LiftText.number($0, in: exercise) }, ["1", "2"])
        // A warm-up is never a drop set.
        XCTAssertFalse(LiftSet(reps: 5, load: 10, completedAt: now, warmUp: true, drop: true).isDrop)
        try workout.updateSet(drop.id, in: id, reps: 10, load: 15, warmUp: true)
        XCTAssertEqual(workout.exercises.first?.drops.count, 0)
    }

    func testPairingMakesTwoASupersetAndEndsCleanly() throws {
        var list = ["Bench press", "Lateral raise", "Triceps pushdown"].map { LiftSplit.Exercise(name: $0, loadMode: .stack) }
        Superset.pairWithNext(&list, at: 1)
        XCTAssertEqual(Superset.partner(of: list[1], in: list)?.name, "Triceps pushdown")
        XCTAssertNil(Superset.partner(of: list[0], in: list))
        // Pairing the first with the second takes the second out of its old pair.
        Superset.pairWithNext(&list, at: 0)
        XCTAssertEqual(Superset.partner(of: list[0], in: list)?.name, "Lateral raise")
        XCTAssertNil(list[2].pair)
        Superset.unpair(&list, at: 1)
        XCTAssertTrue(list.allSatisfy { $0.pair == nil })
        Superset.pairWithNext(&list, at: 2)
        XCTAssertTrue(list.allSatisfy { $0.pair == nil })
        // Removing one leaves the other unpaired.
        Superset.pairWithNext(&list, at: 1)
        list.remove(at: 2)
        Superset.tidy(&list)
        XCTAssertNil(list[1].pair)
    }

    func testSupersetAlternatesAndRestsAfterBoth() throws {
        var raise = LiftSplit.Exercise(name: "Lateral raise", loadMode: .perHand, restSeconds: 60)
        var pushdown = LiftSplit.Exercise(name: "Triceps pushdown", loadMode: .stack)
        let pair = UUID()
        raise.pair = pair
        pushdown.pair = pair
        let bench = LiftSplit.Exercise(name: "Bench press", loadMode: .platesPerSide)
        let plan = split("Push", exercises: [bench, raise, pushdown])
        var workout = LiftWorkout(split: plan, startedAt: now)
        let ids = workout.exercises.map(\.id)
        XCTAssertEqual(workout.exercises.compactMap(\.pair).count, 2)
        let planned: (LiftExercise) -> Int = { _ in 2 }
        XCTAssertEqual(LiftPlan.current(workout, planned: planned), ids[0])

        try workout.addSet(to: ids[1], reps: 12, load: 20, at: now)
        XCTAssertEqual(LiftPlan.current(workout, planned: planned), ids[2])
        let raised = try XCTUnwrap(workout.exercises.first { $0.id == ids[1] })
        XCTAssertEqual(LiftPlan.restAfter(raised, in: workout, split: plan, planned: planned), 0)

        try workout.addSet(to: ids[2], reps: 12, load: 50, at: now.addingTimeInterval(60))
        XCTAssertEqual(LiftPlan.current(workout, planned: planned), ids[1])
        let pushed = try XCTUnwrap(workout.exercises.first { $0.id == ids[2] })
        // The longer of the pair's rests: the pushdown's 90 s against the raise's own 60 s.
        XCTAssertEqual(LiftPlan.restAfter(pushed, in: workout, split: plan, planned: planned), 90)
        XCTAssertEqual(LiftPlan.current(workout, dropping: ids[0], planned: planned), ids[0])

        try workout.unpair(ids[1])
        XCTAssertTrue(workout.exercises.allSatisfy { $0.pair == nil })
        try workout.pairWithNext(ids[1])
        XCTAssertNotNil(workout.exercises.first { $0.id == ids[1] }?.pair)
    }

    func testSupersetRestsOnceARoundInTheEstimate() {
        var raise = LiftSplit.Exercise(name: "Lateral raise", loadMode: .perHand, restSeconds: 90)
        var pushdown = LiftSplit.Exercise(name: "Triceps pushdown", loadMode: .stack, restSeconds: 90)
        // Apart: 2 × 3 × (40 + 90) = 780 s.
        XCTAssertEqual(LiftPlan.minutes(split("Arms", exercises: [raise, pushdown])), 13)
        let pair = UUID()
        raise.pair = pair
        pushdown.pair = pair
        // Paired: 3 × 40 + 3 × (40 + 90) = 510 s.
        XCTAssertEqual(LiftPlan.minutes(split("Arms", exercises: [raise, pushdown])), 9)
    }

    func testFinishTimeUsesOnlySlotsThatFit() {
        let start = Date(timeIntervalSince1970: 0)
        let plan = split("Full", exercises: ["Squat", "Bench press", "Row", "Press", "Deadlift"].map {
            LiftSplit.Exercise(name: $0, loadMode: .platesPerSide, targetSets: 3, restSeconds: 150)
        })
        XCTAssertNil(LiftPlan.fit(plan, from: start, by: start.addingTimeInterval(-1)))
        XCTAssertNil(LiftPlan.fit(plan, from: start, by: start.addingTimeInterval(1199)))
        XCTAssertEqual(LiftPlan.fit(plan, from: start, by: start.addingTimeInterval(1799)), .shorter(20))
        XCTAssertEqual(LiftPlan.fit(plan, from: start, by: start.addingTimeInterval(1800)), .shorter(30))
        XCTAssertEqual(LiftPlan.fit(plan, from: start, by: start.addingTimeInterval(2400)), .shorter(40))
        XCTAssertEqual(LiftPlan.fit(plan, from: start, by: start.addingTimeInterval(2880)), .full)
        XCTAssertNil(LiftPlan.fit(split("Empty", exercises: []), from: start, by: start.addingTimeInterval(3600)))
    }

    func testAShortSessionKeepsTheFirstExercisesAtTwoSets() throws {
        let names = ["Squat", "Bench press", "Row", "Press", "Deadlift"]
        let push = split("Full", exercises: names.map {
            LiftSplit.Exercise(name: $0, loadMode: .platesPerSide, targetSets: 3, restSeconds: 150)
        })
        XCTAssertEqual(LiftPlan.minutes(push), 48)
        XCTAssertNil(LiftPlan.short(push, minutes: 60))
        let thirty = try XCTUnwrap(LiftPlan.short(push, minutes: 30))
        XCTAssertEqual(thirty.setsEach, 2)
        XCTAssertEqual(thirty.kept, 4)
        XCTAssertEqual(thirty.skipped, [push.exercises[4].id])
        XCTAssertEqual(LiftPlan.short(push, minutes: 20)?.kept, 3)
        XCTAssertEqual(LiftText.shortPlan(thirty, of: push), "4 exercises, 2 sets each")

        // The session skips the rest for today, and plans two sets of each kept exercise.
        let workout = LiftWorkout(split: push, startedAt: Date(timeIntervalSince1970: 0), minutes: 30)
        XCTAssertEqual(workout.exercises.map(\.name), Array(names.prefix(4)))
        XCTAssertEqual(workout.setsEach, 2)
        let plan = workout.plan(push)
        XCTAssertEqual(workout.exercises.map { LiftPlan.plannedSets($0, in: plan, last: nil) }, [2, 2, 2, 2])
        XCTAssertEqual(LiftWorkout(split: push, startedAt: Date(timeIntervalSince1970: 0)).exercises.count, 5)
    }
}
