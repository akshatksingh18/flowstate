import XCTest
@testable import FlowState

final class LiftLibraryTests: XCTestCase {
    private let start = TestCalendar.date(2026, 12, 15, 18)

    // MARK: Starter splits

    func testEveryStarterIsValidAndWithinSessionVolume() {
        for starter in StarterSplit.all {
            XCTAssertFalse(starter.workouts.isEmpty, starter.id)
            XCTAssertEqual(Set(starter.workouts.map { LiftName.key($0.name) }).count, starter.workouts.count, starter.id)
            for workout in starter.workouts {
                XCTAssertLessThanOrEqual(workout.name.count, LiftSplit.maxNameLength - 4)
                XCTAssertLessThanOrEqual(workout.exercises.count, LiftSplit.maxExercises)
                for exercise in workout.exercises {
                    XCTAssertNotNil(MuscleWork.guess(exercise.name), "\(exercise.name) works no muscle")
                    XCTAssertGreaterThan(exercise.sets, 0)
                    XCTAssertLessThan(exercise.repRange.low, exercise.repRange.high)
                }
                for (muscle, sets) in StarterSplit.sets(workout) {
                    XCTAssertLessThanOrEqual(sets, 11, "\(workout.name): \(muscle)")
                }
                XCTAssertFalse(workout.exercises.last?.pairWithNext ?? false, "\(workout.name) pairs past its end")
            }
            XCTAssertEqual(Set(starter.liftDays).count, starter.sessionsPerWeek, starter.id)
            XCTAssertTrue(starter.liftDays.allSatisfy { (1...7).contains($0) }, starter.id)
        }
    }

    @MainActor
    func testFiveDayWeekLiftsSundayMondayWednesdayThursdayFriday() {
        XCTAssertEqual(StarterSplit.upperLowerFive.liftDays, [1, 2, 4, 5, 6])
        let lines = StarterSplitView.weekly(.upperLowerFive)
        XCTAssertEqual(lines.first?.muscle, .chest)
        XCTAssertFalse(lines.contains { $0.sets == 0 })
    }

    func testTheStarterPageStartsFromTheLiftDaysAlreadySet() {
        XCTAssertEqual(StarterSplitView.startingDays(saved: [1, 2, 4, 5, 6], suggested: [2, 3, 5, 6]), [1, 2, 4, 5, 6])
        XCTAssertEqual(StarterSplitView.startingDays(saved: nil, suggested: [2, 3, 5, 6]), [2, 3, 5, 6])
        XCTAssertEqual(StarterSplitView.startingDays(saved: [], suggested: [2, 4, 6]), [2, 4, 6])
    }

    @MainActor
    func testAddingAStarterFromTheScreenSetsLiftDays() throws {
        let data = ScreenData(container: try Persistence.makeContainer(inMemory: true), storeError: nil)
        XCTAssertTrue(data.addStarter(.upperLowerFive, unit: .kg, liftDays: [6, 1, 2, 4, 5]))
        XCTAssertEqual(data.preferences.liftDays, [1, 2, 4, 5, 6])
        XCTAssertEqual(data.lifts().splits.map(\.name), ["Upper 1", "Lower 1", "Upper 2", "Lower 2", "Upper 3"])
        XCTAssertTrue(data.addStarter(.fullBody, unit: .kg, liftDays: nil))
        XCTAssertEqual(data.preferences.liftDays, [1, 2, 4, 5, 6])
        XCTAssertEqual(data.lifts().splits.count, 7)
    }

    func testFiveDayUpperLowerUsesCablesForFlyAndPrioritisesChest() throws {
        let starter = StarterSplit.upperLowerFive
        XCTAssertEqual(starter.sessionsPerWeek, 5)
        XCTAssertEqual(starter.workouts.map(\.name), ["Upper 1", "Lower 1", "Upper 2", "Lower 2", "Upper 3"])
        let names = starter.workouts.flatMap(\.exercises).map { $0.name.lowercased() }
        XCTAssertTrue(names.contains("cable fly"))
        XCTAssertFalse(names.contains { $0.contains("pec deck") })
        let week = starter.weeklySets()
        XCTAssertEqual(week[.chest] ?? 0, 15, accuracy: 0.001)
        XCTAssertGreaterThanOrEqual(week[.shoulders] ?? 0, 13)
        XCTAssertGreaterThanOrEqual(week[.quads] ?? 0, 9)
    }

    func testStarterWorkoutsFollowExistingOnesWithFreeNames() throws {
        let existing = [LiftSplit(name: "Upper 1", exercises: [], position: 0), LiftSplit(name: "Upper 1 (2)", exercises: [], position: 1)]
        let added = StarterSplit.upperLowerFive.splits(after: existing, unit: .kg, now: start)
        XCTAssertEqual(added.map(\.name), ["Upper 1 (3)", "Lower 1", "Upper 2", "Lower 2", "Upper 3"])
        XCTAssertEqual(added.map(\.position), [2, 3, 4, 5, 6])
        let upper = try XCTUnwrap(added.first)
        XCTAssertTrue(upper.exercises.allSatisfy { $0.unit == .kg })
        XCTAssertEqual(upper.exercises.first?.repRange, RepRange(low: 6, high: 10))
        XCTAssertEqual(upper.exercises.first?.sets, 3)
        // Preacher curl and pushdown are one superset; nothing else is paired.
        let paired = upper.exercises.filter { $0.pair != nil }
        XCTAssertEqual(paired.map(\.name), ["Preacher curl machine", "Tricep pushdown"])
        XCTAssertEqual(paired[0].pair, paired[1].pair)
    }

    @MainActor
    func testAddingAStarterSavesEveryWorkout() throws {
        let container = try Persistence.makeContainer(inMemory: true)
        let log = LiftLog(context: container.mainContext)
        try log.save(LiftSplit(name: "Mine", exercises: [], position: 0))
        try log.addStarter(.upperLowerFive, unit: .lb, now: start)
        let splits = try log.splits().sorted { ($0.position ?? 0) < ($1.position ?? 0) }
        XCTAssertEqual(splits.map(\.name), ["Mine", "Upper 1", "Lower 1", "Upper 2", "Lower 2", "Upper 3"])
        // A second add never fails on names.
        try log.addStarter(.upperLowerFive, unit: .lb, now: start)
        XCTAssertEqual(try log.splits().count, 11)
    }

    // MARK: Merge

    private let pulldown = LiftMerge.Identity(name: "Lat pulldown", loadMode: .stack, unit: .lb)
    private let typo = LiftMerge.Identity(name: "Lat pull down", loadMode: .stack, unit: .lb)

    private func done(_ names: [String], daysAgo: Int, mode: LoadMode = .stack) -> LiftWorkout {
        let date = start.addingTimeInterval(-Double(daysAgo) * 86_400)
        return LiftWorkout(startedAt: date, endedAt: date.addingTimeInterval(3_600), exercises: names.map {
            LiftExercise(name: $0, loadMode: mode, sets: [LiftSet(reps: 10, load: 100, completedAt: date)])
        })
    }

    func testMergeRenamesSessionsAndSplitsOnly() throws {
        let both = done(["lat pull down", "Seated row"], daysAgo: 3)
        let other = done(["Seated row"], daysAgo: 2)
        var swapped = done(["Lat pulldown"], daysAgo: 1)
        swapped.exercises[0].insteadOf = "Lat pull down"
        let split = LiftSplit(name: "Pull", exercises: [LiftSplit.Exercise(name: "Lat pull down", loadMode: .stack, targetSets: 4),
                                                        LiftSplit.Exercise(name: "Seated row", loadMode: .stack)])
        let changes = try LiftMerge.merge(typo, into: pulldown, workouts: [both, other, swapped], splits: [split])
        XCTAssertEqual(changes.workouts.map(\.id), [both.id, swapped.id])
        XCTAssertEqual(changes.workouts[0].exercises.map(\.name), ["Lat pulldown", "Seated row"])
        XCTAssertEqual(changes.workouts[0].exercises[0].sets, both.exercises[0].sets)
        XCTAssertEqual(changes.workouts[1].exercises[0].insteadOf, "Lat pulldown")
        XCTAssertEqual(changes.splits.first?.exercises.map(\.name), ["Lat pulldown", "Seated row"])
        XCTAssertEqual(changes.splits.first?.exercises.first?.targetSets, 4)
    }

    func testMergeRefusesTheSameExerciseOrADifferentLoad() {
        XCTAssertThrowsError(try LiftMerge.check(pulldown, into: LiftMerge.Identity(name: " lat PULLDOWN", loadMode: .stack, unit: .lb))) {
            XCTAssertEqual($0 as? LiftMerge.Failure, .sameExercise)
        }
        XCTAssertThrowsError(try LiftMerge.check(typo, into: LiftMerge.Identity(name: "Lat pulldown", loadMode: .stack, unit: .kg))) {
            XCTAssertEqual($0 as? LiftMerge.Failure, .differentLoad)
        }
        XCTAssertThrowsError(try LiftMerge.check(typo, into: LiftMerge.Identity(name: "Lat pulldown", loadMode: .total, unit: .lb))) {
            XCTAssertEqual($0 as? LiftMerge.Failure, .differentLoad)
        }
        // A different setup of the same name merges, taking the target's setup.
        XCTAssertNoThrow(try LiftMerge.check(LiftMerge.Identity(name: "Lat pulldown", loadMode: .stack, unit: .lb, equipmentNote: "wide"), into: pulldown))
    }

    func testMergedNotesKeepBoth() {
        XCTAssertEqual(LiftMerge.note(source: "Seat 4", target: nil), "Seat 4")
        XCTAssertEqual(LiftMerge.note(source: nil, target: "Seat 5"), "Seat 5")
        XCTAssertEqual(LiftMerge.note(source: "Seat 5", target: "Seat 5"), "Seat 5")
        XCTAssertEqual(LiftMerge.note(source: "Seat 4", target: "Seat 5"), "Seat 5\n\nSeat 4")
    }

    // MARK: Exercise library

    private func session(_ exercises: [LiftExercise], daysAgo: Int, active: Bool = false) -> LiftWorkout {
        let date = start.addingTimeInterval(-Double(daysAgo) * 86_400)
        return LiftWorkout(startedAt: date, endedAt: active ? nil : date.addingTimeInterval(3_600), exercises: exercises)
    }

    private func lifted(_ name: String, _ sets: [(Double, Int)], unit: LoadUnit = .lb, warmUp: Bool = false) -> LiftExercise {
        LiftExercise(name: name, loadMode: .stack, unit: unit,
                     sets: sets.map { LiftSet(reps: $0.1, load: $0.0, completedAt: start, warmUp: warmUp) })
    }

    func testLibraryListsEachSetupOnceByMuscleMostDoneFirst() {
        let finished = [
            session([lifted("Incline press machine", [(70, 10)]), lifted("Lat pulldown", [(100, 10)])], daysAgo: 7),
            session([lifted("Lat pulldown", [(110, 9)]), lifted("Cable fly", [(25, 15)])], daysAgo: 3),
            session([lifted("lat pulldown ", [(120, 8)]), lifted("Lat pulldown", [(50, 10)], unit: .kg)], daysAgo: 1),
            session([lifted("Leg press", [(200, 12)], warmUp: true)], daysAgo: 1),
        ]
        let running = session([lifted("Pec deck", [(50, 12)])], daysAgo: 0, active: true)
        let library = LiftLibrary(finished: finished + [running], splits: [])

        XCTAssertEqual(library.groups.map(\.muscle), [.chest, .back])
        XCTAssertEqual(library.groups[0].entries.map(\.exercise.name), ["Cable fly", "Incline press machine"])
        let back = library.groups[1].entries
        XCTAssertEqual(back.map(\.exercise.unit), [.lb, .kg])
        XCTAssertEqual(back[0].sessions.count, 3)
        XCTAssertEqual(back[0].exercise.name, "lat pulldown", "the newest instance names it")
        XCTAssertEqual(back[0].heaviest?.set.load, 120)
        XCTAssertEqual(back[0].mostReps?.set.reps, 10)
        XCTAssertEqual(library.entry(back[0].id), back[0])
        XCTAssertEqual(LiftLibrary.Entry.id(lifted("LAT PULLDOWN", [])), back[0].id)

        XCTAssertEqual(library.filtered("FLY").flatMap(\.entries).map(\.exercise.name), ["Cable fly"])
        XCTAssertEqual(library.filtered("  ").count, 2)
        XCTAssertTrue(library.filtered("squat").isEmpty)
    }

    func testMergeTargetsAreLoggedTheSameWay() {
        let finished = [session([lifted("Lat pull down", [(100, 10)]), lifted("Lat pulldown", [(110, 9)]),
                                 lifted("Seated row", [(90, 10)]), lifted("Lat pulldown", [(50, 10)], unit: .kg),
                                 LiftExercise(name: "Dumbbell row", loadMode: .perHand, sets: [LiftSet(reps: 10, load: 40, completedAt: start)])],
                                daysAgo: 1)]
        let library = LiftLibrary(finished: finished, splits: [])
        let typo = library.entries.first { $0.exercise.name == "Lat pull down" }
        XCTAssertEqual(typo.map { library.mergeTargets(for: $0).map(\.exercise.name) }, ["Lat pulldown", "Seated row"])
    }

    func testLibraryTrendWords() {
        let up = LiftProgress.Trend.up(change: 6.2, byEstimate: true, sessions: 6, from: start, to: start)
        XCTAssertEqual(LiftText.trendShort(up), "+6%")
        XCTAssertEqual(LiftText.trendLine(up), "Up 6% over the last 6 sessions.")
        let down = LiftProgress.Trend.down(change: 2, byEstimate: false, sessions: 3, from: start, to: start)
        XCTAssertEqual(LiftText.trendShort(down), "−2 reps")
        XCTAssertEqual(LiftText.trendLine(down), "Down 2 reps at the same load over the last 3 sessions.")
        XCTAssertEqual(LiftText.trendShort(.tooFew), "new")
        XCTAssertNil(LiftText.trendShort(.incomparable))
        XCTAssertNil(LiftText.trendLine(.tooFew))
    }

    @MainActor
    func testMergingFromTheScreenMovesTheSessions() throws {
        let container = try Persistence.makeContainer(inMemory: true)
        let data = ScreenData(container: container, storeError: nil)
        let log = container.mainContext
        for name in ["Lat pull down", "Lat pulldown"] {
            var workout = try LiftLog(context: log).start(at: start)
            let id = try workout.addExercise(name, loadMode: .stack)
            try workout.addSet(to: id, reps: 10, load: 100, at: start)
            try LiftLog(context: log).finish(workout, at: start.addingTimeInterval(1_800))
        }
        XCTAssertEqual(LiftLibrary(finished: data.lifts().finished, splits: []).entries.count, 2)
        XCTAssertTrue(data.mergeExercise(typo, into: pulldown))
        let entries = LiftLibrary(finished: data.lifts().finished, splits: []).entries
        XCTAssertEqual(entries.map(\.exercise.name), ["Lat pulldown"])
        XCTAssertEqual(entries.first?.sessions.count, 2)
        XCTAssertFalse(data.mergeExercise(pulldown, into: pulldown))
    }

    @MainActor
    func testLogMergeJoinsHistoryAndNotes() throws {
        let container = try Persistence.makeContainer(inMemory: true)
        let log = LiftLog(context: container.mainContext)
        var old = try log.start(at: start.addingTimeInterval(-86_400 * 7))
        let id = try old.addExercise("Lat pull down", loadMode: .stack)
        try old.addSet(to: id, reps: 10, load: 120, at: start.addingTimeInterval(-86_400 * 7))
        try log.finish(old, at: start.addingTimeInterval(-86_400 * 7 + 1_800))
        try log.setNote("Thighs under the pad", for: "Lat pull down")
        let target = LiftExercise(name: "Lat pulldown", loadMode: .stack)
        XCTAssertNil(try log.lastPerformance(of: target))

        let changes = try log.merge(typo, into: pulldown)
        XCTAssertEqual(changes.sessions, 1)
        XCTAssertEqual(try log.lastPerformance(of: target)?.best.load, 120)
        XCTAssertEqual(try log.notes(), [LiftName.key("Lat pulldown"): "Thighs under the pad"])
    }

    func testClosingTheSearchKeepsTheNameItFilledIn() {
        XCTAssertEqual(AddExerciseView.name("", search: "bench", before: "benc"), "bench")
        XCTAssertEqual(AddExerciseView.name("bench", search: "", before: "bench"), "bench", "closed or cleared")
        XCTAssertEqual(AddExerciseView.name("b", search: "", before: "b"), "", "deleted letter by letter")
    }
}
