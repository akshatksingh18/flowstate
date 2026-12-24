import XCTest
@testable import FlowState

/// Rep ranges, reps left and warm-ups.
final class LiftAimTests: XCTestCase {
    private let start = TestCalendar.date(2026, 11, 28, 18)
    private let us = Locale(identifier: "en_US")
    private let range = RepRange(low: 8, high: 10)

    private func set(_ load: Double, _ reps: Int, warmUp: Bool = false) -> LiftSet {
        LiftSet(reps: reps, load: load, completedAt: start, warmUp: warmUp)
    }

    private func bench(_ sets: [LiftSet]) -> LiftExercise {
        LiftExercise(name: "Bench press", loadMode: .platesPerSide, sets: sets)
    }

    private func workout(_ sets: [LiftSet], daysAgo: Double) -> LiftWorkout {
        let date = start.addingTimeInterval(-daysAgo * 86_400)
        return LiftWorkout(startedAt: date, endedAt: date.addingTimeInterval(3_600), exercises: [bench(sets)])
    }

    @MainActor
    func testStrengthIsComparedAcrossDaysOnly() {
        let calendar = TestCalendar.utc
        let today = [workout([set(60, 5)], daysAgo: 0), workout([set(50, 5)], daysAgo: 0.01)]
        XCTAssertTrue(ProgressComparison.changes(today, calendar: calendar).isEmpty)
        let rows = ProgressComparison.changes(today + [workout([set(40, 8)], daysAgo: 14)], calendar: calendar)
        XCTAssertEqual(rows.map(\.label), ["Bench press"])
        XCTAssertEqual(rows.first?.value?.contains("40"), true)
    }

    // MARK: Rep range

    func testAimGoesUpOnlyWhenEveryPlannedSetReachedTheTop() {
        let done = Array(repeating: set(85, 10), count: 3)
        XCTAssertEqual(range.aim(today: [], last: [], planned: 3, unit: .lb), .reach(next: nil))
        XCTAssertEqual(range.aim(today: [], last: done, planned: 3, unit: .lb), .goUp(next: 90, today: false))
        XCTAssertEqual(range.aim(today: done, last: [], planned: 3, unit: .lb), .goUp(next: 90, today: true))
        XCTAssertEqual(range.aim(today: Array(done.prefix(2)), last: done, planned: 3, unit: .lb), .reach(next: 90))
        XCTAssertEqual(range.aim(today: [set(85, 10), set(85, 9), set(85, 10)], last: [], planned: 3, unit: .lb), .reach(next: 90))
        // A lighter set isn't the same load.
        XCTAssertEqual(range.aim(today: [set(85, 10), set(85, 10), set(80, 10)], last: [], planned: 3, unit: .lb), .reach(next: 90))
        XCTAssertEqual(range.aim(today: [set(60, 10)], last: [], planned: 1, unit: .kg), .goUp(next: 62.5, today: true))
    }

    func testSuggestionAddsARepBeforeLoad() {
        func offer(_ today: [LiftSet], _ last: [LiftSet], range: RepRange? = RepRange(low: 8, high: 10)) -> [Double]? {
            LiftPlan.suggestion(bench(today), last: bench(last), range: range, planned: 3).map { [$0.load, Double($0.reps)] }
        }
        let short = [set(85, 8), set(85, 8), set(85, 7)]
        XCTAssertEqual(offer([], short), [85, 9])
        XCTAssertEqual(offer([], short, range: nil), [85, 8])
        // A set already at the top stays there until every set is.
        XCTAssertEqual(offer([], [set(85, 10), set(85, 9), set(85, 9)]), [85, 10])
        XCTAssertEqual(offer([], Array(repeating: set(85, 10), count: 3)), [90, 8])
        // Today's set before it wins: the reps were chosen today.
        XCTAssertEqual(offer([set(85, 9)], short), [85, 9])
        XCTAssertNil(offer([], []))
    }

    func testFirstWarmUpsRampTo40And80PercentOfTheWorkingLoad() {
        let last = bench([set(85, 8), set(85, 8)])
        func warmUp(_ today: LiftExercise, last: LiftExercise?) -> [Double]? {
            LiftPlan.suggestion(today, last: last, warmUp: true).map { [$0.load, Double($0.reps)] }
        }
        // 85 a side with a 45 lb bar is 215 lb: 86 and 172 lb, so 20 and 65 a side.
        XCTAssertEqual(warmUp(bench([]), last: last), [20, 6])
        XCTAssertEqual(warmUp(bench([set(20, 6, warmUp: true)]), last: last), [65, 6])
        // Last time's warm-ups win.
        XCTAssertEqual(warmUp(bench([]), last: bench([set(45, 5, warmUp: true), set(85, 8)])), [45, 5])
        let dumbbell = LiftExercise(name: "Curl", loadMode: .perHand, sets: [])
        let lastCurl = LiftExercise(name: "Curl", loadMode: .perHand, sets: [set(50, 10)])
        XCTAssertEqual(warmUp(dumbbell, last: lastCurl), [20, 6])
        let dip = LiftExercise(name: "Dip", loadMode: .addedWeight, sets: [])
        XCTAssertNil(warmUp(dip, last: LiftExercise(name: "Dip", loadMode: .addedWeight, sets: [set(25, 8)])))
        XCTAssertNil(warmUp(bench([]), last: nil))
    }

    func testTheFooterSaysWhyOneMoreRepAndWhenItStalled() {
        XCTAssertEqual(LiftText.oneMore(last: set(85, 8), offered: 9), "8 reps last time; one more today.")
        XCTAssertEqual(LiftText.oneMore(last: set(85, 1), offered: 2), "1 rep last time; one more today.")
        XCTAssertNil(LiftText.oneMore(last: set(85, 10), offered: 10))
        XCTAssertNil(LiftText.oneMore(last: nil, offered: 9))
        XCTAssertEqual(LiftText.stall(.stalled), "No new best in your last 3 sessions.")
        XCTAssertNil(LiftText.stall(.tooFew))
    }

    func testChoicesKeepACustomRangeInOrder() {
        XCTAssertEqual(RepRange.choices(including: nil), RepRange.choices)
        XCTAssertEqual(RepRange.choices(including: range), RepRange.choices)
        let custom = RepRange(low: 4, high: 6)
        let offered = RepRange.choices(including: custom)
        XCTAssertEqual(offered.count, RepRange.choices.count + 1)
        XCTAssertEqual(offered[1], custom)
    }

    func testAimWording() {
        XCTAssertEqual(LiftText.aim(range, .reach(next: nil), unit: .lb, locale: us), "Aim: 8 to 10 reps.")
        XCTAssertEqual(LiftText.aim(range, .reach(next: 90), unit: .lb, locale: us),
                       "Aim: 8 to 10 reps. When every set reaches 10, go up to 90 lb.")
        XCTAssertEqual(LiftText.aim(range, .goUp(next: 62.5, today: true), unit: .kg, locale: us),
                       "Every set reached 10: go up to 62.5 kg next time.")
        XCTAssertEqual(LiftText.aim(range, .goUp(next: 90, today: false), unit: .lb, locale: us),
                       "Aim: 8 to 10 reps. Every set reached 10 last time, so go up to 90 lb.")
        let plan = LiftSplit.Exercise(name: "Bench press", loadMode: .platesPerSide, repRange: range)
        XCTAssertEqual(LiftText.detail(plan), "Plates per side · 3 sets of 8–10 · rest 2:30")
        XCTAssertEqual(LiftText.detail(plan, sets: 2), "Plates per side · 2 sets of 8–10 · rest 2:30", "a shorter session")
    }

    func testRangeComesFromTheSplitExerciseFirst() {
        let source = LiftSplit.Exercise(name: "Bench press", loadMode: .platesPerSide)
        let split = LiftSplit(name: "Push", exercises: [source], createdAt: start)
        var linked = bench([])
        linked.repRange = range
        XCTAssertEqual(LiftPlan.repRange(linked, in: nil), range)
        linked.splitExerciseID = source.id
        XCTAssertNil(LiftPlan.repRange(linked, in: split))
    }

    func testSyncCarriesTheRangeAndMusclesToUnstartedExercises() {
        let work = MuscleWork(main: [.triceps])
        var split = LiftSplit(name: "Push", exercises: [LiftSplit.Exercise(name: "Press", loadMode: .total, repRange: range, muscles: work)],
                              createdAt: start)
        var session = LiftWorkout(startedAt: start)
        session.sync(with: split)
        XCTAssertEqual(session.exercises.map(\.repRange), [range])
        XCTAssertEqual(session.exercises.map(\.muscles), [work])
        split.exercises[0].repRange = nil
        session.sync(with: split)
        XCTAssertNil(session.exercises[0].repRange)
    }

    func testDoneBeforeFillsWhatTheNewestLeftOpen() {
        var past = workout([set(85, 8)], daysAgo: 3)
        past.exercises[0].repRange = range
        let found = LiftPlan.doneBefore([past, workout([set(85, 8)], daysAgo: 1)], splits: [])
        XCTAssertEqual(found.map(\.repRange), [range])
    }

    // MARK: Reps left

    func testRepsLeftIsKeptWithinItsAnswers() throws {
        var session = LiftWorkout(startedAt: start, exercises: [bench([])])
        let id = session.exercises[0].id
        let logged = try session.addSet(to: id, reps: 8, load: 85, at: start)
        XCTAssertEqual(session.newestSet?.number, 1)
        try session.setRepsLeft(9, of: logged.id, in: id)
        XCTAssertEqual(session.newestSet?.set.repsLeft, LiftSet.mostRepsLeft)
        try session.setRepsLeft(nil, of: logged.id, in: id)
        XCTAssertNil(session.newestSet?.set.repsLeft)
        XCTAssertEqual([0, 1, 4].map { LiftText.left($0) }, ["none left", "1 left", "4 or more left"])
    }

    func testASetSavedBeforeTheseFieldsStillReads() throws {
        let json = "{\"id\":\"\(UUID().uuidString)\",\"reps\":5,\"load\":100,\"completedAt\":0}"
        let old = try JSONDecoder().decode(LiftSet.self, from: Data(json.utf8))
        XCTAssertFalse(old.isWarmUp)
        XCTAssertNil(old.repsLeft)
    }

    // MARK: Warm-ups

    func testWarmUpsCountForNothing() {
        let warmed = workout([set(45, 10, warmUp: true), set(85, 8), set(85, 7)], daysAgo: 0)
        XCTAssertEqual(warmed.setCount, 2)
        let past = workout([set(200, 10, warmUp: true), set(80, 8)], daysAgo: 7)
        let history = LiftProgress.history(of: bench([]), in: [past])
        XCTAssertEqual(history.first?.best.load, 80)
        XCTAssertEqual(history.first?.totalReps, 8)
        XCTAssertEqual(LiftProgress.versusLast(warmed.exercises[0], past.exercises[0])?.compared, 1)
        XCTAssertEqual(LiftProgress.nextToBeat(bench([set(45, 10, warmUp: true)]), past.exercises[0])?.load, 80)
        XCTAssertEqual(LiftProgress.repRecords(history).map { $0.load }, [80])
        XCTAssertEqual(LiftPlan.plannedSets(bench([]), in: nil, last: past.exercises[0]), 1)
    }

    func testNumbersSkipWarmUps() {
        let exercise = bench([set(45, 10, warmUp: true), set(85, 8), set(65, 5, warmUp: true), set(85, 8)])
        XCTAssertEqual(exercise.sets.map { LiftText.number($0, in: exercise) }, ["W", "1", "W", "2"])
    }

    func testSuggestionAndLastTimeMatchLikeWithLike() {
        let last = bench([set(45, 10, warmUp: true), set(85, 8)])
        let warm = LiftPlan.suggestion(bench([]), last: last, warmUp: true)
        XCTAssertEqual(warm?.load, 45)
        XCTAssertEqual(LiftPlan.suggestion(bench([]), last: last)?.load, 85)
        // No warm-ups last time: the ramp's first step, 40% of 215 lb, 20 a side.
        XCTAssertEqual(LiftPlan.suggestion(bench([]), last: bench([set(85, 8)]), warmUp: true)?.load, 20)
        let today = bench([set(50, 10, warmUp: true), set(90, 6)])
        XCTAssertEqual(LiftPlan.lastTime(today.sets[0], of: today, last: last)?.load, 45)
        XCTAssertEqual(LiftPlan.lastTime(today.sets[1], of: today, last: last)?.load, 85)
    }

    func testASetCanBecomeAWarmUpAndLosesItsAnswer() throws {
        var session = LiftWorkout(startedAt: start, exercises: [bench([])])
        let id = session.exercises[0].id
        let logged = try session.addSet(to: id, reps: 8, load: 85, at: start)
        try session.setRepsLeft(2, of: logged.id, in: id)
        try session.updateSet(logged.id, in: id, reps: 8, load: 85, warmUp: true)
        XCTAssertEqual(session.setCount, 0)
        XCTAssertNil(session.exercises[0].sets[0].repsLeft)
        XCTAssertNil(session.newestSet)
        XCTAssertFalse(session.isEmpty)
        try session.updateSet(logged.id, in: id, reps: 8, load: 85, warmUp: false)
        XCTAssertEqual(session.setCount, 1)
    }
}
