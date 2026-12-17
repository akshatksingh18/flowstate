import XCTest
@testable import FlowState

final class StreaksTests: XCTestCase {
    private let calendar = TestCalendar.utc
    private let locale = Locale(identifier: "en_US")
    /// A Sunday; with Monday weeks the week began on Nov 23.
    private let today = Day(year: 2026, month: 11, day: 29)

    private func day(_ month: Int, _ day: Int) -> Day { Day(year: 2026, month: month, day: day) }

    private func run(_ month: Int, _ day: Int, metres: Double?) -> DailyInputs {
        let start = TestCalendar.date(2026, month, day, 7)
        return storedDay(self.day(month, day), workouts: [
            WorkoutRecord(activity: WorkoutRecord.running, start: start, end: start.addingTimeInterval(1_800), activeEnergy: nil,
                          fromWatch: true, distance: metres),
        ])
    }

    private func walk(_ month: Int, _ day: Int, metres: Double) -> DailyInputs {
        let start = TestCalendar.date(2026, month, day, 18)
        return storedDay(self.day(month, day), workouts: [
            WorkoutRecord(activity: WorkoutRecord.walking, start: start, end: start.addingTimeInterval(3_600), activeEnergy: nil,
                          fromWatch: true, distance: metres),
        ])
    }

    /// A November day whose main sleep began at `hour`:`minute`, the evening before or, past midnight, that morning.
    private func slept(_ day: Int, _ hour: Int, _ minute: Int = 0) -> DailyInputs {
        let start = hour >= 12 ? TestCalendar.date(2026, 11, day - 1, hour, minute) : TestCalendar.date(2026, 11, day, hour, minute)
        return storedDay(self.day(11, day), sleep: night(start: start, asleepHours: 7.5))
    }

    private func lift(_ day: Int, _ exercises: [LiftExercise]) -> LiftWorkout {
        let start = TestCalendar.date(2026, 11, day, 17)
        return LiftWorkout(startedAt: start, endedAt: start.addingTimeInterval(3_600), exercises: exercises)
    }

    private func bench(_ load: Double, _ reps: Int, on day: Int) -> LiftExercise {
        LiftExercise(name: "Bench press", loadMode: .platesPerSide,
                     sets: [LiftSet(reps: reps, load: load, completedAt: TestCalendar.date(2026, 11, day, 17, 10))])
    }

    private func pullUps(_ reps: Int, on day: Int) -> LiftExercise {
        LiftExercise(name: "Pull-up", loadMode: .addedWeight,
                     sets: [LiftSet(reps: reps, load: 0, completedAt: TestCalendar.date(2026, 11, day, 17, 20))])
    }

    // MARK: Runs of days

    func testRunCountsBackFromYesterdayUntilTodayIsLogged() {
        let days: Set<Day> = [day(11, 1), day(11, 2), day(11, 3), day(11, 4), day(11, 5), day(11, 6), day(11, 27), day(11, 28)]
        let before = StreaksModel.run(days, today: today, calendar: calendar)
        XCTAssertEqual(before.current, 2)
        XCTAssertEqual(before.best, 6)

        let logged = StreaksModel.run(days.union([today]), today: today, calendar: calendar)
        XCTAssertEqual(logged.current, 3)
        XCTAssertEqual(logged.best, 6)

        XCTAssertEqual(StreaksModel.run([day(11, 20)], today: today, calendar: calendar).current, 0)
        XCTAssertEqual(StreaksModel.run([], today: today, calendar: calendar).best, 0)
        XCTAssertEqual(StreaksModel.run([day(12, 1), day(12, 2)], today: today, calendar: calendar).best, 0)
    }

    func testUpToTwoMissedDaysInAnySevenKeepARun() {
        // Nov 22–28 with Nov 24 and 26 missed: two rest days in 7 keep the run at 5.
        let twoOff: Set<Day> = [day(11, 22), day(11, 23), day(11, 25), day(11, 27), day(11, 28)]
        XCTAssertEqual(StreaksModel.run(twoOff, today: today, calendar: calendar).current, 5)
        XCTAssertEqual(StreaksModel.run(twoOff, today: today, calendar: calendar).best, 5)

        // Two in a row are fine; a third missed day inside the same 7 ends it.
        let pair: Set<Day> = [day(11, 22), day(11, 23), day(11, 26), day(11, 27), day(11, 28)]
        XCTAssertEqual(StreaksModel.run(pair, today: today, calendar: calendar).current, 5)
        let three: Set<Day> = [day(11, 20), day(11, 22), day(11, 25), day(11, 26), day(11, 27), day(11, 28)]
        XCTAssertEqual(StreaksModel.run(three, today: today, calendar: calendar).current, 5, "Nov 21 is the third missed day in 7")

        // A missed day a week later is a new allowance.
        let spaced: Set<Day> = [day(11, 14), day(11, 16), day(11, 17), day(11, 18), day(11, 19), day(11, 20), day(11, 21),
                                day(11, 22), day(11, 24), day(11, 25), day(11, 26), day(11, 27), day(11, 28)]
        XCTAssertEqual(StreaksModel.run(spaced, today: today, calendar: calendar).current, 13)

        // Rest mode days don't use the allowance, and today is never missed while open.
        let rested: Set<Day> = [day(11, 21), day(11, 22), day(11, 23)]
        let restMode: Set<Day> = [day(11, 24), day(11, 25), day(11, 26)]
        XCTAssertEqual(StreaksModel.run(rested.union([day(11, 28)]), today: today, rest: restMode, calendar: calendar).current, 4)
    }

    // MARK: Streaks

    func testFoodStreakWording() {
        let going = StreaksModel.foodStreak((current: 3, best: 6))
        XCTAssertEqual(going.label, "Food logged")
        XCTAssertEqual(going.sub, "3 days in a row · best 6")
        XCTAssertEqual(going.value, "3")
        XCTAssertEqual(going.fraction, 0.5, accuracy: 1e-9)
        XCTAssertEqual(StreaksModel.foodStreak((current: 1, best: 1)).sub, "1 day in a row · best 1")
        XCTAssertEqual(StreaksModel.foodStreak((current: 0, best: 6)).sub, "Log food today to start again · best 6")
        let none = StreaksModel.foodStreak((current: 0, best: 0))
        XCTAssertEqual(none.sub, "Log food to start a streak")
        XCTAssertEqual(none.fraction, 0)
    }

    func testBedtimeStreakUsesTheUsualOnsetOfTheNightsBefore() {
        // Five 23:00 nights to judge against, then 23:10 (on time), 01:00 (late, a rest day) and three on time.
        let inputs = [slept(20, 23), slept(21, 23), slept(22, 23), slept(23, 23), slept(24, 23),
                      slept(25, 23, 10), slept(26, 1), slept(27, 23), slept(28, 22, 40), slept(29, 23, 25)]
        let history = ScoreHistory(inputs, calendar: calendar)
        let onTime = StreaksModel.onTimeNights(inputs, history: history, calendar: calendar)
        XCTAssertEqual(onTime.judged, 5)
        XCTAssertEqual(onTime.nights, [day(11, 25), day(11, 27), day(11, 28), day(11, 29)])

        let streak = StreaksModel.bedtimeStreak(inputs, history: history, today: today, calendar: calendar)
        XCTAssertEqual(streak.label, "Bedtime within 30 min of usual")
        XCTAssertEqual(streak.sub, "4 nights in a row")
        XCTAssertEqual(streak.value, "4")
        XCTAssertEqual(streak.fraction, 4.0 / 7, accuracy: 1e-9)
    }

    func testBedtimeStreakWaitsForFiveEarlierNights() {
        let inputs = [slept(26, 23), slept(27, 23), slept(28, 23), slept(29, 23)]
        let streak = StreaksModel.bedtimeStreak(inputs, history: ScoreHistory(inputs, calendar: calendar), today: today,
                                                calendar: calendar)
        XCTAssertEqual(streak.value, "—")
        XCTAssertEqual(streak.sub, "Needs 5 earlier nights first")
        XCTAssertEqual(streak.fraction, 0)
    }

    func testLiftStreakCountsThisWeeksFinishedSessions() {
        let weekStart = today.weekStart(weekday: 2, calendar: calendar)
        XCTAssertEqual(weekStart, day(11, 23))
        let finished = [lift(22, []), lift(24, []), lift(27, [])]
        let streak = StreaksModel.liftStreak(finished, splitCount: 3, weekStart: weekStart, today: today, calendar: calendar)
        XCTAssertEqual(streak.label, "Lift sessions this week")
        XCTAssertEqual(streak.value, "2/3")
        XCTAssertEqual(streak.sub, "Split: 3 workouts")
        XCTAssertEqual(streak.fraction, 2.0 / 3, accuracy: 1e-9)

        XCTAssertEqual(StreaksModel.liftStreak(finished, splitCount: 1, weekStart: weekStart, today: today, calendar: calendar).sub,
                       "Split: 1 workout")
        let noSplit = StreaksModel.liftStreak(finished, splitCount: 0, weekStart: weekStart, today: today, calendar: calendar)
        XCTAssertEqual(noSplit.value, "2")
        XCTAssertEqual(noSplit.sub, "No split set · the plan comes from it")
        XCTAssertEqual(noSplit.fraction, 0)
    }

    // MARK: Milestones

    func testLongestRun() throws {
        let inputs = [run(11, 9, metres: 8_400), run(11, 20, metres: 5_000), run(11, 21, metres: nil), walk(11, 22, metres: 12_000)]
        let longest = try XCTUnwrap(StreaksModel.longestRun(inputs, calendar: calendar, locale: locale))
        XCTAssertEqual(longest.value, "8.4")
        XCTAssertEqual(longest.label, "Longest run")
        XCTAssertEqual(longest.sub, "km · Nov 9")
        XCTAssertTrue(longest.reached)
        let miles = try XCTUnwrap(StreaksModel.longestRun(inputs, units: Units(distance: .mi), calendar: calendar, locale: locale))
        XCTAssertEqual(miles.value, "5.2")
        XCTAssertEqual(miles.sub, "mi · Nov 9")
        XCTAssertNil(StreaksModel.longestRun([walk(11, 22, metres: 12_000)], calendar: calendar, locale: locale))
    }

    func testLiftRecordIsTheNewestSessionsFirstRecord() throws {
        let finished = [lift(24, [bench(80, 5, on: 24), pullUps(8, on: 24)]), lift(27, [bench(85, 5, on: 27), pullUps(10, on: 27)])]
        let record = try XCTUnwrap(StreaksModel.liftRecord(finished, calendar: calendar, locale: locale))
        XCTAssertEqual(record.value, "85×5")
        XCTAssertEqual(record.label, "Bench press")
        XCTAssertEqual(record.sub, "lb · Nov 27")

        let bodyweight = [lift(24, [pullUps(8, on: 24)]), lift(27, [pullUps(10, on: 27)])]
        let reps = try XCTUnwrap(StreaksModel.liftRecord(bodyweight, calendar: calendar, locale: locale))
        XCTAssertEqual(reps.value, "10")
        XCTAssertEqual(reps.label, "Pull-up")
        XCTAssertEqual(reps.sub, "reps · Nov 27")

        let half = [lift(24, [bench(42.5, 5, on: 24)]), lift(27, [bench(42.5, 6, on: 27)])]
        XCTAssertEqual(StreaksModel.liftRecord(half, calendar: calendar, locale: locale)?.value, "42.5×6")

        XCTAssertNil(StreaksModel.liftRecord([lift(27, [bench(85, 5, on: 27)])], calendar: calendar, locale: locale))
    }

    func testOlderRecordShowsWhenTheNewestSessionHasNone() throws {
        let finished = [lift(20, [bench(80, 5, on: 20)]), lift(24, [bench(85, 5, on: 24)]), lift(27, [bench(80, 5, on: 27)])]
        let record = try XCTUnwrap(StreaksModel.liftRecord(finished, calendar: calendar, locale: locale))
        XCTAssertEqual(record.value, "85×5")
        XCTAssertEqual(record.sub, "lb · Nov 24")
    }

    func testNightsTrackedStepsUp() throws {
        let week = (23...29).map { slept($0, 23) }
        let reached = try XCTUnwrap(StreaksModel.nightsTracked(week, calendar: calendar, locale: locale))
        XCTAssertEqual(reached.value, "7")
        XCTAssertEqual(reached.sub, "since Nov 23")
        XCTAssertTrue(reached.reached)

        let ten = (20...29).map { slept($0, 23) } + [storedDay(day(11, 30), steps: 100)]
        let next = try XCTUnwrap(StreaksModel.nightsTracked(ten, calendar: calendar, locale: locale))
        XCTAssertEqual(next.value, "10")
        XCTAssertEqual(next.sub, "next: 14")
        XCTAssertEqual(next.fraction, 10.0 / 14, accuracy: 1e-9)
        XCTAssertFalse(next.reached)

        XCTAssertNil(StreaksModel.nightsTracked([storedDay(today, steps: 100)], calendar: calendar, locale: locale))
    }

    func testMonthDistanceCountsRunsAndWalksThisMonth() throws {
        let inputs = [run(10, 30, metres: 10_000), run(11, 9, metres: 8_400), walk(11, 20, metres: 5_000), run(11, 21, metres: nil)]
        let month = try XCTUnwrap(StreaksModel.monthDistance(inputs, today: today, locale: locale))
        XCTAssertEqual(month.label, "100 km month")
        XCTAssertEqual(month.value, "13")
        XCTAssertEqual(month.sub, "13 of 100 km")
        XCTAssertEqual(month.fraction, 0.134, accuracy: 1e-9)
        let miles = try XCTUnwrap(StreaksModel.monthDistance(inputs, today: today, units: Units(distance: .mi), locale: locale))
        XCTAssertEqual(miles.label, "100 km month")
        XCTAssertEqual(miles.value, "8")
        XCTAssertEqual(miles.sub, "8 of 62.1 mi")
        XCTAssertEqual(miles.fraction, 0.134, accuracy: 1e-9)
        XCTAssertNil(StreaksModel.monthDistance([run(11, 21, metres: nil)], today: today, locale: locale))
    }

    func testMonthRunsAgainstTheBestMonth() throws {
        let inputs = [run(10, 1, metres: nil), run(10, 5, metres: nil), run(10, 9, metres: nil), run(11, 9, metres: 8_400),
                      run(11, 20, metres: 5_000), walk(11, 22, metres: 3_000)]
        let runs = try XCTUnwrap(StreaksModel.monthRuns(inputs, today: today))
        XCTAssertEqual(runs.value, "2")
        XCTAssertEqual(runs.label, "Runs this month")
        XCTAssertEqual(runs.sub, "best month 3")
        XCTAssertEqual(runs.fraction, 2.0 / 3, accuracy: 1e-9)
        XCTAssertNil(StreaksModel.monthRuns([walk(11, 22, metres: 3_000)], today: today))
    }

    func testGreenWeekNeedsAScoredDay() {
        let inputs = (23...29).map { slept($0, 23) }
        XCTAssertNil(StreaksModel.greenWeek(history: ScoreHistory(inputs, calendar: calendar), weekStart: day(11, 23), today: today,
                                            calendar: calendar))
    }

    // MARK: The whole model

    func testMakeOrdersThePanelsAndIgnoresFutureDays() {
        let inputs = [run(11, 9, metres: 8_400), run(11, 30, metres: 30_000)] + (20...29).map { slept($0, 23) }
        let model = StreaksModel.make(history: inputs, foodDays: [day(11, 28), today], finishedLifts: [], splitCount: 2,
                                      today: today, weekday: 2, calendar: calendar, locale: locale)
        XCTAssertEqual(model.streaks.map(\.label), ["Food logged", "Bedtime within 30 min of usual", "Lift sessions this week"])
        XCTAssertEqual(model.streaks[0].value, "2")
        XCTAssertEqual(model.streaks[2].value, "0/2")
        XCTAssertEqual(model.milestones.map(\.label), ["Longest run", "Nights tracked", "100 km month", "Runs this month"])
        XCTAssertEqual(model.milestones[0].value, "8.4")
        XCTAssertEqual(model.milestones[3].value, "1")
    }

    func testEmptyHistoryHasStreaksButNoMilestones() {
        let model = StreaksModel.make(history: [], foodDays: [], finishedLifts: [], splitCount: 0, today: today, weekday: 2,
                                      calendar: calendar, locale: locale)
        XCTAssertEqual(model.streaks.count, 3)
        XCTAssertEqual(model.streaks[1].value, "—")
        XCTAssertTrue(model.milestones.isEmpty)
    }

    @MainActor
    func testFoodDaysReadsTheLog() throws {
        let container = try Persistence.makeContainer(inMemory: true)
        let data = ScreenData(container: container, storeError: nil)
        XCTAssertEqual(data.foodDays(), [])

        let log = FoodLog(context: container.mainContext, calendar: calendar)
        let oats = Food(name: "Oats", nutrientsPerBase: Nutrients(energy: 389, protein: 16.9))
        _ = try log.log(oats, amount: 40, slot: .breakfast, on: day(11, 27), now: TestCalendar.date(2026, 11, 27, 8))
        _ = try log.log(oats, amount: 40, slot: .snack, on: day(11, 27), now: TestCalendar.date(2026, 11, 27, 16))
        _ = try log.log(oats, amount: 40, slot: .breakfast, on: today, now: TestCalendar.date(2026, 11, 29, 8))
        XCTAssertEqual(data.foodDays(), [day(11, 27), today])
    }
}
