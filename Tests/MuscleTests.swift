import XCTest
@testable import FlowState

/// What exercises work, the week's sets per muscle, and the strength lines.
final class MuscleTests: XCTestCase {
    private let now = TestCalendar.date(2026, 11, 28, 18)
    private let us = Locale(identifier: "en_US")

    private func sets(_ count: Int, _ load: Double = 100) -> [LiftSet] {
        (0..<count).map { _ in LiftSet(reps: 5, load: load, completedAt: now) }
    }

    private func exercise(_ name: String, _ sets: [LiftSet], mode: LoadMode = .platesPerSide, muscles: MuscleWork? = nil) -> LiftExercise {
        LiftExercise(name: name, loadMode: mode, sets: sets, muscles: muscles)
    }

    private func workout(_ date: Date, _ exercises: [LiftExercise]) -> LiftWorkout {
        LiftWorkout(startedAt: date, endedAt: date.addingTimeInterval(3_600), exercises: exercises)
    }

    // MARK: Muscles

    func testNamesAreGuessed() {
        let expected: [(name: String, main: [Muscle])] = [
            ("Bench press", [.chest]), ("Incline dumbbell press", [.chest]), ("Incline curl", [.biceps]),
            ("Seated leg curl", [.hamstrings]), ("Leg press", [.quads]), ("Romanian deadlift", [.hamstrings]),
            ("Deadlift", [.hamstrings, .glutes]), ("Barbell row", [.back]), ("Pull-ups", [.back]),
            ("Lat pulldown", [.back]), ("Triceps pushdown", [.triceps]), ("Overhead press", [.shoulders]),
            ("Face pull", [.shoulders]), ("Calf raise", [.calves]), ("Cable crunch", [.abs]), ("Close-grip bench press", [.triceps]),
        ]
        for (name, main) in expected { XCTAssertEqual(MuscleWork.guess(name)?.main, main, name) }
        XCTAssertEqual(MuscleWork.guess("Bench press")?.helping, [.triceps, .shoulders])
        XCTAssertNil(MuscleWork.guess("Throw"))
        XCTAssertNil(MuscleWork.guess(""))
    }

    func testRolesChangeInTheListsOrder() {
        let work = MuscleWork(main: [.chest], helping: [.triceps])
        XCTAssertEqual(work.share(.chest), 1)
        XCTAssertEqual(work.share(.triceps), 0.5)
        XCTAssertEqual(work.share(.back), 0)
        XCTAssertEqual(work.role(.triceps), .helps)
        XCTAssertEqual(work.with(.triceps, .main), MuscleWork(main: [.chest, .triceps]))
        XCTAssertEqual(work.with(.shoulders, .helps), MuscleWork(main: [.chest], helping: [.shoulders, .triceps]))
        XCTAssertTrue(work.with(.chest, .none).with(.triceps, .none).isEmpty)
        XCTAssertEqual(LiftText.muscles(work), "Chest, helped by triceps")
        XCTAssertEqual(LiftText.muscles(MuscleWork(main: [.hamstrings, .glutes])), "Hamstrings and glutes")
        XCTAssertEqual(LiftText.muscles(MuscleWork(main: [])), "None")
    }

    func testOneChoiceCoversEverySession() {
        let own = MuscleWork(main: [.triceps]), newer = MuscleWork(main: [.back]), older = MuscleWork(main: [.abs])
        let split = LiftSplit(name: "Push", exercises: [LiftSplit.Exercise(name: "Bench press", loadMode: .total, muscles: own)], createdAt: now)
        let past = [
            workout(now.addingTimeInterval(-86_400), [exercise("Thing", [], muscles: newer), exercise("bench PRESS", [], muscles: newer)]),
            workout(now.addingTimeInterval(-200_000), [exercise("Thing", [], muscles: older)]),
        ]
        let book = MuscleBook(splits: [split], finished: past)
        XCTAssertEqual(book.work("Bench press"), own)
        XCTAssertEqual(book.work("thing"), newer)
        XCTAssertEqual(book.work("Squat")?.main, [.quads])
        XCTAssertNil(book.work("Mystery"))
    }

    // MARK: Week

    func testSetsPerMuscleBesideAUsualWeek() {
        let warm = LiftSet(reps: 10, load: 45, completedAt: now, warmUp: true)
        // Weeks start on Monday 23 November.
        let current = workout(TestCalendar.date(2026, 11, 24, 18), [exercise("Bench press", [warm] + sets(3)), exercise("Mystery", sets(2))])
        let last = workout(TestCalendar.date(2026, 11, 18, 18), [exercise("Bench press", sets(4))])
        let before = workout(TestCalendar.date(2026, 11, 11, 18), [exercise("Bench press", sets(5)), exercise("Curl", sets(2))])
        let book = MuscleBook(splits: [], finished: [])
        let week = MuscleWeek.compute([current, last, before], book: book, now: now, weekday: 2, calendar: TestCalendar.utc)
        XCTAssertEqual(week.rows, [
            MuscleWeek.Row(muscle: .chest, sets: 3, usual: 4.5),
            MuscleWeek.Row(muscle: .shoulders, sets: 1.5, usual: 2.5),
            MuscleWeek.Row(muscle: .biceps, sets: 0, usual: 1),
            MuscleWeek.Row(muscle: .triceps, sets: 1.5, usual: 2.5),
        ])
        XCTAssertEqual(week.missing, [.biceps])
        XCTAssertEqual(week.unknown, ["Mystery"])
        XCTAssertEqual(week.largest, 4.5)
        XCTAssertEqual(LiftText.muscleSets(week.rows[1], locale: us), "1½")
        XCTAssertEqual(LiftText.muscleUsual(week.rows[1], locale: us), "usual 2½")
        XCTAssertEqual(LiftText.half(0.5, locale: us), "½")
        XCTAssertEqual(LiftText.half(6, locale: us), "6")
        let note = LiftText.muscleNote(week)
        XCTAssertTrue(note.hasPrefix("The white mark is your usual week, not a target."))
        XCTAssertTrue(note.contains("None yet this week for biceps."))
        XCTAssertTrue(note.contains("Not counted: Mystery."))

        // A week with nothing yet doesn't list every muscle.
        let fresh = MuscleWeek.compute([last, before], book: book, now: now, weekday: 2, calendar: TestCalendar.utc)
        XCTAssertFalse(LiftText.muscleNote(fresh).contains("None yet"))

        // One earlier week isn't a usual.
        let young = MuscleWeek.compute([current, last], book: book, now: now, weekday: 2, calendar: TestCalendar.utc)
        XCTAssertEqual(young.rows.map(\.usual), [nil, nil, nil])
        XCTAssertEqual(LiftText.muscleSets(young.rows[0], locale: us), "3")
        XCTAssertFalse(LiftText.muscleNote(young).contains("white mark"))
    }

    func testTwelveWeeksNameTheFewest() {
        let lifted = [TestCalendar.date(2026, 11, 17, 18), TestCalendar.date(2026, 11, 10, 18),
                      TestCalendar.date(2026, 11, 3, 18), TestCalendar.date(2026, 10, 27, 18)]
        var done = lifted.map { workout($0, [exercise("Bench press", sets(4))]) }
        done[0].exercises.append(exercise("Calf raise", sets(1)))
        // This week's session isn't counted.
        let current = workout(TestCalendar.date(2026, 11, 24, 18), [exercise("Squat", sets(5))])
        let book = MuscleBook(splits: [], finished: [])

        let span = MuscleSpan.compute(done + [current], book: book, now: now, weekday: 2, calendar: TestCalendar.utc)
        XCTAssertEqual(span?.weeksLifted, 4)
        XCTAssertEqual(span?.rows.map(\.muscle), [.chest, .shoulders, .triceps, .calves])
        XCTAssertEqual(span?.rows.map(\.sets), [4, 2, 2, 0.5])
        XCTAssertEqual(span?.fewest, [.calves, .triceps])
        let note = span.map(LiftText.muscleSpanNote) ?? ""
        XCTAssertTrue(note.hasPrefix("Fewest: calves and triceps."))
        XCTAssertTrue(note.contains("no number is a target"))

        // Three lifted weeks are too few.
        XCTAssertNil(MuscleSpan.compute(Array(done.prefix(3)), book: book, now: now, weekday: 2, calendar: TestCalendar.utc))
    }

    // MARK: Strength

    private func sessions(_ loads: [Double], mode: LoadMode = .platesPerSide) -> [LiftWorkout] {
        loads.enumerated().map { (index: Int, load: Double) -> LiftWorkout in
            let back = Double(loads.count - 1 - index) * 7 + 1
            return workout(now.addingTimeInterval(-back * 86_400), [exercise("Bench press", sets(2, load), mode: mode)])
        }
    }

    func testStrengthIsTheLineThroughEverySession() throws {
        let trend = try XCTUnwrap(StrengthTrend.compute(sessions([100, 102.5, 105, 107.5]), now: now).first)
        XCTAssertEqual(trend.sessions, 4)
        // 245 to 260 lb with the bar.
        XCTAssertEqual(trend.change, 15.0 / 245 * 100, accuracy: 1e-6)
        XCTAssertEqual(try XCTUnwrap(trend.oneRepMax), 260 * (1 + 5.0 / 30), accuracy: 1e-6)
        XCTAssertEqual(trend.best.load, 107.5)
        XCTAssertTrue(trend.isClear)
        XCTAssertEqual(LiftText.strength(trend), "+6% · 1-rep max about")
    }

    func testStrengthNeedsEnoughSessionsAndAWholeLoad() throws {
        XCTAssertTrue(StrengthTrend.compute(sessions([100, 105, 110]), now: now).isEmpty)
        XCTAssertTrue(StrengthTrend.compute(sessions([5, 10, 20, 25], mode: .addedWeight), now: now).isEmpty)
        XCTAssertTrue(StrengthTrend.compute(sessions([100, 105, 110, 115]), now: now.addingTimeInterval(100 * 86_400)).isEmpty)
        let hands = try XCTUnwrap(StrengthTrend.compute(sessions([50, 50, 50, 50], mode: .perHand), now: now).first)
        XCTAssertNil(hands.oneRepMax)
        XCTAssertFalse(hands.isClear)
        XCTAssertEqual(LiftText.strength(hands), "Within 2%, no clear change")
    }
}
