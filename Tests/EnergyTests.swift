import XCTest
@testable import FlowState

/// Energy v2 with the synthetic person of calories.md: 80 kg, 178 cm, 30, male.
final class EnergyTests: XCTestCase {
    private let calendar = TestCalendar.utc
    private let day = Day(year: 2026, month: 12, day: 2)
    private let man = Profile(birthday: Day(year: 1996, month: 1, day: 1), sex: .male, heightCentimeters: 178)
    private var person: Energy.Person { Energy.Person(kilograms: 80, bmr: 1_767.5) }
    private var rate: Double { 1_767.5 / 1_440 }

    private func at(_ hour: Int, _ minute: Int = 0, day offset: Int = 0) -> Date {
        TestCalendar.date(2026, 12, 2 + offset, hour, minute)
    }

    private func night(_ start: Date, _ end: Date) -> SleepNight {
        SleepNight(start: start, end: end, asleepSeconds: end.timeIntervalSince(start), awakeSeconds: 0, stageSeconds: [:],
                   interruptions: 0, fromWatch: true)
    }

    private func energy(now: Date, inputs: DailyInputs? = nil, sleep: [DateInterval], sessions: [Energy.Session] = [],
                        digestion: Double = 0, offset: Double? = nil, bedtime: Date? = nil) -> Energy {
        Energy.day(day, now: now, person: person, inputs: inputs, sleep: sleep, sleepAssumed: false, sessions: sessions,
                   digestion: digestion, offset: offset, bedtime: bedtime ?? at(23), calendar: calendar)
    }

    // MARK: Rates

    func testPersonFromMifflin() throws {
        let ready = try XCTUnwrap(Energy.person(day, kilograms: 80, profile: man).value)
        XCTAssertEqual(ready.bmr, 1_767.5, accuracy: 1e-9)
        XCTAssertEqual(Energy.bmr(kilograms: 60, centimetres: 165, age: 30, sex: .female), 1_320.25, accuracy: 1e-9)
        XCTAssertEqual(Energy.person(day, kilograms: nil, profile: man), .waiting(.missing("a weigh-in in the last 7 days")))
        XCTAssertEqual(Energy.person(day, kilograms: 80, profile: Profile()), .waiting(.missing("height in Apple Health")))
    }

    func testAgeOnBirthday() {
        let profile = Profile(birthday: Day(year: 1996, month: 11, day: 29))
        XCTAssertEqual(profile.age(on: Day(year: 2026, month: 11, day: 28)), 29)
        XCTAssertEqual(profile.age(on: Day(year: 2026, month: 11, day: 29)), 30)
        XCTAssertNil(Profile().age(on: day))
    }

    func testDigestionUsesTheMiddleOfEachRange() throws {
        let day = Nutrients(energy: 2_395, protein: 180, carbs: 250, fat: 75)
        XCTAssertEqual(try XCTUnwrap(day.digestionEnergy), 265.125, accuracy: 1e-9)
        XCTAssertEqual(try XCTUnwrap(Nutrients(energy: 400, protein: 20).digestionEnergy), 40, accuracy: 1e-9)
        XCTAssertNil(Nutrients.unknown.digestionEnergy)
    }

    // MARK: The day

    func testDeskDayCountsEveryMinuteOnce() {
        let sleep = [DateInterval(start: at(23, day: -1), end: at(7)), DateInterval(start: at(23), end: at(7, day: 1))]
        let whole = energy(now: at(1, day: 1), inputs: storedDay(day, distance: 3_000), sleep: sleep)
        XCTAssertTrue(whole.isWholeDay)
        XCTAssertEqual(whole.asleepMinutes, 480, accuracy: 1e-9)
        XCTAssertEqual(whole.awakeMinutes, 960, accuracy: 1e-9)
        XCTAssertEqual(whole.walking, 120, accuracy: 1e-9)
        // 2,241: about 350 more than v1 (resting rate plus walking, 1,888) for the same day, from the awake time.
        XCTAssertEqual(whole.total, 2_241, accuracy: 0.01)
        XCTAssertNil(whole.byMidnight)
        XCTAssertNil(whole.match)
    }

    func testSoFarAndByMidnightWithTheMatch() throws {
        let sleep = [DateInterval(start: at(23, day: -1), end: at(6, 40))]
        let soFar = energy(now: at(18, 40), sleep: sleep, offset: 170, bedtime: at(23))
        XCTAssertEqual(soFar.asleepMinutes, 400, accuracy: 1e-9)
        XCTAssertEqual(soFar.awakeMinutes, 720, accuracy: 1e-9)
        XCTAssertEqual(try XCTUnwrap(soFar.match), 170 * 1_120 / 1_440, accuracy: 1e-9)
        XCTAssertEqual(soFar.total, 1_772.07, accuracy: 0.01)
        // The whole day at the same rates: 460 minutes asleep, 980 awake, all of the match.
        XCTAssertEqual(try XCTUnwrap(soFar.byMidnight), 1_734 * rate + 170, accuracy: 1e-6)
    }

    func testAMissingNightIsAssumedFromTheTarget() {
        let nights = Energy.nights(day, ending: nil, next: nil, finished: true, target: 8 * 3_600, calendar: calendar)
        XCTAssertTrue(nights.assumed)
        XCTAssertEqual(nights.windows, [DateInterval(start: at(23, day: -1), end: at(7)), DateInterval(start: at(23), end: at(7, day: 1))])
        let today = Energy.nights(day, ending: night(at(0, 30), at(7)), next: nil, finished: false, target: 8 * 3_600, calendar: calendar)
        XCTAssertFalse(today.assumed)
        XCTAssertEqual(today.windows.count, 1)
    }

    func testUsualBedtimeIsTheMedianStart() {
        let nights = [night(at(22, 30, day: -3), at(6, day: -2)), night(at(23, day: -2), at(7, day: -1)), night(at(0, 30), at(7))]
        XCTAssertEqual(Energy.usualBedtime(day, nights: nights, target: 8 * 3_600, calendar: calendar), at(23))
        XCTAssertEqual(Energy.usualBedtime(day, nights: [], target: 8 * 3_600, calendar: calendar), at(23))
    }

    func testOffsetMeetsTheLearnedCalories() {
        let learned = LearnedMaintenance(daily: 2_690, margin: 120, days: 28)
        XCTAssertEqual(Energy.offset(learned: learned, models: [2_500, 2_540]), 170)
        XCTAssertNil(Energy.offset(learned: nil, models: [2_500]))
        XCTAssertNil(Energy.offset(learned: learned, models: []))
    }

    func testRunsAndOtherWorkoutsTakeTheirMinutesAndWalksStayAwake() {
        let run = WorkoutRecord(activity: WorkoutRecord.running, start: at(7), end: at(7, 30), activeEnergy: 400, fromWatch: true,
                                distance: 5_000, elevationGain: 50)
        let ride = WorkoutRecord(activity: 13, start: at(12), end: at(12, 30), activeEnergy: 200, fromWatch: true)
        let walk = WorkoutRecord(activity: WorkoutRecord.walking, start: at(17), end: at(17, 30), activeEnergy: 90, fromWatch: true,
                                 distance: 2_500)
        let inputs = storedDay(day, distance: 12_500, workouts: [run, ride, walk])
        let result = energy(now: at(20), inputs: inputs, sleep: [DateInterval(start: at(23, day: -1), end: at(7))])
        XCTAssertEqual(result.sessions.map(\.kind), [.run, .workout(13)])
        XCTAssertEqual(result.sessions[0].kilocalories, 30 * rate + 80 * (5 + 0.225), accuracy: 1e-9)
        XCTAssertEqual(result.sessions[1].kilocalories, 30 * rate + 200, accuracy: 1e-9)
        XCTAssertEqual(result.awakeMinutes, 20 * 60 - 420 - 60, accuracy: 1e-9)
        XCTAssertEqual(try XCTUnwrap(result.walkingKilometres), 7.5, accuracy: 1e-9)
    }

    func testALoggedSessionReplacesTheWatchWorkoutAndItsDistance() throws {
        var walk = TreadmillSession.start(at: at(17, 5))
        walk.set(at: at(17, 5)) { $0.grade = 5 }
        walk.endedAt = at(17, 35)
        let session = try XCTUnwrap(Treadmill.energy(walk, kilograms: 80))
        let indoor = WorkoutRecord(activity: 52, start: at(17, 4), end: at(17, 36), activeEnergy: 128, fromWatch: true, distance: 2_300)
        let strength = WorkoutRecord(activity: 50, start: at(17, 10), end: at(17, 30), activeEnergy: 100, fromWatch: true)
        let inputs = storedDay(day, distance: 6_400, workouts: [indoor, strength])
        let result = energy(now: at(18), inputs: inputs, sleep: [], sessions: [session])
        XCTAssertEqual(result.sessions.map(\.kind), [.treadmill])
        XCTAssertEqual(result.sessions[0].kilocalories, 214.82, accuracy: 0.01)
        XCTAssertEqual(try XCTUnwrap(result.walkingKilometres), (6_400 - 3.0 * Treadmill.metresPerSecondPerMph * 1_800) / 1_000, accuracy: 1e-9)
        XCTAssertEqual(result.awakeMinutes, 18 * 60 - 30, accuracy: 1e-9)
    }

    func testASessionStillRunningCountsSoFar() throws {
        let lift = Energy.Session(kind: .lift, interval: DateInterval(start: at(17), end: at(19)), kilocalories: 400, low: 300, high: 500)
        let result = energy(now: at(18), sleep: [], sessions: [lift])
        XCTAssertEqual(result.sessions[0].kilocalories, 200, accuracy: 1e-9)
        XCTAssertEqual(try XCTUnwrap(result.sessions[0].low), 150, accuracy: 1e-9)
    }

    // MARK: Treadmill

    func testTreadmillEquations() {
        let speed = 3.0 * Treadmill.metresPerSecondPerMph
        let walk = TreadmillSession.Segment(start: at(17), mode: .walk, speed: speed, grade: 5)
        XCTAssertEqual(Treadmill.perMinute(walk, kilograms: 80) * 30 - 30 * rate, 178.0, accuracy: 0.01)
        let flat = TreadmillSession.Segment(start: at(17), mode: .walk, speed: speed, grade: 0)
        XCTAssertEqual(Treadmill.perMinute(flat, kilograms: 80) * 30 - 30 * rate, 115.2, accuracy: 0.01)
        let run = TreadmillSession.Segment(start: at(17), mode: .run, speed: 6 * Treadmill.metresPerSecondPerMph, grade: 1)
        XCTAssertEqual(Treadmill.perMinute(run, kilograms: 80), 14.854, accuracy: 0.001)
        let stairs = TreadmillSession.Segment(start: at(17), mode: .stairs, stepsPerMinute: 60)
        XCTAssertEqual(Treadmill.perMinute(stairs, kilograms: 80), 12.44, accuracy: 1e-9)
        XCTAssertEqual(Treadmill.climbingOxygen(stepsPerMinute: 60) / 3.5, 8.89, accuracy: 0.01)
    }

    func testHoldingTheRailsTakesItsShareOffAWalk() {
        XCTAssertEqual(Treadmill.railsCut(grade: 0), 0)
        XCTAssertEqual(Treadmill.railsCut(grade: 4), 0.16, accuracy: 1e-9)
        XCTAssertEqual(Treadmill.railsCut(grade: 8), 0.21, accuracy: 1e-9)
        XCTAssertEqual(Treadmill.railsCut(grade: 15), 0.26, accuracy: 1e-9)
        let speed = 3.0 * Treadmill.metresPerSecondPerMph
        let free = TreadmillSession.Segment(start: at(17), mode: .walk, speed: speed, grade: 8)
        var held = free
        held.rails = true
        XCTAssertEqual(Treadmill.perMinute(held, kilograms: 80), Treadmill.perMinute(free, kilograms: 80) * 0.79, accuracy: 1e-9)
        var running = held
        running.mode = .run
        XCTAssertFalse(running.holdsRails)
    }

    func testChangesStartANewPartUnlessWithinHalfAMinute() {
        var session = TreadmillSession.start(at: at(17))
        session.set(at: at(17, 0).addingTimeInterval(10)) { $0.grade = 2 }
        XCTAssertEqual(session.segments.count, 1)
        XCTAssertEqual(session.segments[0].grade, 2)
        session.set(at: at(17, 10)) { $0.grade = 5 }
        XCTAssertEqual(session.segments.count, 2)
        session.set(at: at(17, 10).addingTimeInterval(20)) { $0.grade = 2 }
        XCTAssertEqual(session.segments.count, 1, "Back to the part before within 30 s: the change is undone")
        session.set(at: at(17, 20)) { $0.grade = 2 }
        XCTAssertEqual(session.segments.count, 1, "No change, no new part")
        session.endedAt = at(17, 30)
        XCTAssertEqual(Treadmill.metres(session), 3.0 * Treadmill.metresPerSecondPerMph * 1_800, accuracy: 1e-6)
        XCTAssertEqual(session.mode(now: at(18)), .walk)
    }

    @MainActor
    func testTreadmillLogKeepsOneSessionAndDropsShortOnes() throws {
        let container = try Persistence.makeContainer(inMemory: true)
        let log = TreadmillLog(context: container.mainContext)
        let walk = try log.start(at: at(17))
        XCTAssertThrowsError(try log.start(at: at(17, 1))) { XCTAssertEqual($0 as? TreadmillLog.Failure, .sessionAlreadyActive) }
        try log.finish(walk, at: at(17, 30))
        XCTAssertNil(try log.active())
        XCTAssertEqual(try log.all().first?.endedAt, at(17, 30))
        let short = try log.start(at: at(18))
        try log.finish(short, at: at(18).addingTimeInterval(30))
        XCTAssertEqual(try log.all().count, 1)
    }

    func testTreadmillPageWords() throws {
        var session = TreadmillSession.start(at: at(17, 5))
        session.set(at: at(17, 15)) { $0.grade = 5 }
        let units = Units(distance: .mi)
        let model = TreadmillModel.make(session, kilograms: 80, now: at(17, 27), units: units, locale: Locale(identifier: "en_US"))
        XCTAssertEqual(model.clock, "22:00")
        let timed = TreadmillModel.make(session, kilograms: nil, now: at(17, 27), units: units, calendar: TestCalendar.utc)
        XCTAssertEqual(timed.span, "Started 17:05")
        XCTAssertNil(timed.kcal)
        XCTAssertEqual(model.speed, "3.0")
        XCTAssertEqual(model.speedUnit, "mph")
        XCTAssertEqual(model.grade, "5")
        XCTAssertEqual(model.parts.map(\.time), ["0:00–10:00", "10:00–now"])
        XCTAssertEqual(model.parts.map(\.setting), ["3.0 mph · 0%", "3.0 mph · 5%"])
        XCTAssertEqual(model.railsSub, "Assumed hands off")
        XCTAssertEqual(TreadmillModel.clock(3_900), "1:05:00")
        let up = TreadmillModel.stepped(speed: 3.0 * Treadmill.metresPerSecondPerMph, by: 1, units: units)
        XCTAssertEqual(TreadmillModel.display(speed: up, units: units), 3.1, accuracy: 1e-9)
        XCTAssertEqual(TreadmillModel.display(speed: TreadmillModel.stepped(speed: 0.4, by: -5, units: units), units: units),
                       TreadmillModel.display(speed: 0.4, units: units), accuracy: 1e-9)
    }

    // MARK: Lifting

    private func pull(gapAt: Int? = nil, rest: TimeInterval = 165) -> LiftWorkout {
        let start = at(16, 5)
        var times = (0..<18).map { start.addingTimeInterval(180 + Double($0) * rest) }
        if let gapAt { times = times.enumerated().map { $0.offset >= gapAt ? $0.element.addingTimeInterval(7 * 60) : $0.element } }
        let sets = times.map { LiftSet(reps: 10, load: 100, completedAt: $0) }
        return LiftWorkout(
            startedAt: start, endedAt: (times.last ?? start).addingTimeInterval(135),
            exercises: [LiftExercise(name: "Lat pulldown", loadMode: .stack, sets: Array(sets.prefix(10)), muscles: MuscleWork(main: [.back])),
                        LiftExercise(name: "Biceps curl", loadMode: .stack, sets: Array(sets.suffix(8)), muscles: MuscleWork(main: [.biceps]))],
            splitName: "Pull"
        )
    }

    func testLiftSessionFromBigMuscleShare() throws {
        let book = MuscleBook(splits: [], finished: [])
        let energy = try XCTUnwrap(LiftEnergy.estimate(pull(), book: book, person: person))
        XCTAssertEqual(energy.minutes, 52, accuracy: 1e-9)
        XCTAssertEqual(energy.met, 3.5 + 1.5 * 10 / 18, accuracy: 1e-9)
        XCTAssertEqual(energy.big, [.back])
        XCTAssertFalse(energy.dense)
        XCTAssertEqual(energy.gapMinutes, 0)
        XCTAssertEqual(energy.kilocalories, 297.86, accuracy: 0.01)
        XCTAssertEqual(energy.low, 204.24, accuracy: 0.01)
        XCTAssertEqual(energy.high, 391.47, accuracy: 0.01)

        let words = LiftText.calories(energy, locale: Locale(identifier: "en_US"))
        XCTAssertEqual(words.sub, "56% of sets for big muscles (back) · 4.3 × your resting rate · afterburn included")
        XCTAssertEqual(words.value, "204–391")
    }

    func testASessionWithoutBigMusclesNamesThem() throws {
        var arms = pull()
        arms.exercises = arms.exercises.filter { $0.name == "Biceps curl" }
        let energy = try XCTUnwrap(LiftEnergy.estimate(arms, book: MuscleBook(splits: [], finished: []), person: person))
        XCTAssertTrue(energy.big.isEmpty)
        XCTAssertTrue(LiftText.calories(energy).sub.hasPrefix("No leg, glute or back sets · "))
    }

    func testALongGapCountsAsAwakeTime() throws {
        let energy = try XCTUnwrap(LiftEnergy.estimate(pull(gapAt: 9), book: MuscleBook(splits: [], finished: []), person: person))
        XCTAssertEqual(energy.longGaps, 1)
        XCTAssertEqual(energy.gapMinutes, 9.75, accuracy: 1e-9)
        XCTAssertEqual(energy.minutes, 59, accuracy: 1e-9)
        XCTAssertEqual(energy.liftingMinutes, 49.25, accuracy: 1e-9)
        let lifting = 49.25 * rate * (1 + (energy.met - 1) * 1.1)
        XCTAssertEqual(energy.kilocalories, lifting + 9.75 * rate * Energy.awakeFactor, accuracy: 1e-9)
        XCTAssertTrue(LiftText.calories(energy).sub.hasSuffix("one 10 min gap counted as awake time"))
    }

    func testMostSetsUnderAMinuteApartIsACircuit() throws {
        let energy = try XCTUnwrap(LiftEnergy.estimate(pull(rest: 45), book: MuscleBook(splits: [], finished: []), person: person))
        XCTAssertTrue(energy.dense)
        XCTAssertEqual(energy.met, LiftEnergy.denseMET)
    }

    func testAnEmptySessionHasNoCalories() {
        let empty = LiftWorkout(startedAt: at(16), endedAt: at(17))
        XCTAssertNil(LiftEnergy.estimate(empty, book: MuscleBook(splits: [], finished: []), person: person))
    }

    // MARK: Screens

    func testFoodPanelParts() throws {
        var walk = TreadmillSession.start(at: at(17, 5))
        walk.endedAt = at(17, 35)
        let lift = try XCTUnwrap(LiftEnergy.estimate(pull(), book: MuscleBook(splits: [], finished: []), person: person))
        let sessions = [try XCTUnwrap(Treadmill.energy(walk, kilograms: 80)), lift.session(id: UUID(), title: "Pull")]
        let day = energy(now: at(18, 40), inputs: storedDay(self.day, distance: 4_000, activeEnergy: 700, basalEnergy: 1_710),
                         sleep: [DateInterval(start: at(23, day: -1), end: at(6, 40))], sessions: sessions, digestion: 200)
        let eaten = NutrientTotals([Nutrients(energy: 1_850, protein: 140, carbs: 180, fat: 63)])
        let model = BurnedModel.make(day, kilograms: 80, profile: man, day: self.day, eaten: eaten, isToday: true,
                                     locale: Locale(identifier: "en_US"))
        XCTAssertEqual(model.parts.map(\.label), ["Asleep", "Awake", "Walking", "Pull", "Treadmill walk", "Digestion"])
        XCTAssertEqual(model.caption, "so far today")
        XCTAssertEqual(model.basis, "From 80.0 kg (7-day average), 178 cm, age 30: resting rate 1,768 a day")
        XCTAssertEqual(model.parts[5].sub, "1,850 kcal eaten, 140 g protein")
        XCTAssertEqual(model.apple, "2,410")
        XCTAssertNotNil(model.byMidnight)
        XCTAssertNotNil(model.unmatched)
        XCTAssertTrue(try XCTUnwrap(model.parts.first { $0.label == "Pull" }).sub.hasPrefix("52 min · likely 204–391"))
    }

    func testDoneTodayShowsTreadmillAndLiftCalories() throws {
        var walk = TreadmillSession.start(at: at(17, 5))
        walk.endedAt = at(17, 35)
        let workout = pull()
        let lift = try XCTUnwrap(LiftEnergy.estimate(workout, book: MuscleBook(splits: [], finished: []), person: person))
        let indoor = WorkoutRecord(activity: 52, start: at(17, 4), end: at(17, 36), activeEnergy: 128, fromWatch: true)
        let rows = TodayDone.make(day: day, finished: [workout], workouts: [indoor], strain: nil, treadmill: [walk],
                                  calories: [lift.session(id: workout.id, title: "Pull"), try XCTUnwrap(Treadmill.energy(walk, kilograms: 80))],
                                  calendar: calendar, locale: Locale(identifier: "en_US"))
        XCTAssertEqual(rows.map(\.label), ["Pull", "Treadmill walk"])
        XCTAssertTrue(rows[0].sub.hasSuffix("204–391 kcal"))
        XCTAssertTrue(rows[1].sub.hasPrefix("30 min · "))
    }
}
