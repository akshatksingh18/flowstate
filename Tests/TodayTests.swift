import XCTest
@testable import FlowState

final class TodayTests: XCTestCase {
    private let calendar = TestCalendar.utc
    private let us = Locale(identifier: "en_US")
    /// A Saturday.
    private let today = Day(year: 2026, month: 11, day: 28)
    private let now = TestCalendar.date(2026, 11, 28, 18)

    private func recovery(_ band: Recovery.Band, _ shares: [(Recovery.Input, Double)] = []) -> Recovery {
        Recovery(score: 50, z: 0, band: band,
                 contributions: shares.map { .init(input: $0.0, value: 1, usual: 1, z: $0.1, share: $0.1) }, hrvSevenDayMean: nil)
    }

    private func split(_ name: String, _ position: Int) -> LiftSplit {
        LiftSplit(name: name, exercises: [.init(name: "Bench press", loadMode: .platesPerSide)],
                  createdAt: now.addingTimeInterval(-30 * 86_400), position: position)
    }

    private func session(_ split: LiftSplit?, at start: Date, minutes: Double = 60) -> LiftWorkout {
        LiftWorkout(startedAt: start, endedAt: start.addingTimeInterval(minutes * 60),
                    exercises: [LiftExercise(name: "Bench press", loadMode: .platesPerSide, unit: .kg,
                                             sets: [LiftSet(reps: 8, load: 60, completedAt: start)])],
                    splitID: split?.id, splitName: split?.name)
    }

    // MARK: Sentence

    func testMorningSaysHowRecoveredAndWhatIsNext() {
        var facts = TodaySentence.Facts()
        facts.recovery = recovery(.green, [(.hrv, 0.4)])
        facts.hrv = .inside
        facts.asleep = 7.5 * 3_600
        facts.next = "Push day"
        let sentence = TodaySentence.today(facts, hour: 8)
        XCTAssertEqual(sentence.title, "Well recovered. Push day is next.")
        XCTAssertEqual(sentence.detail, "You slept 7h 30m, and your HRV is in your usual range.")
    }

    func testALowScoreNamesItsMainCauseAndOffersNoTraining() {
        var facts = TodaySentence.Facts()
        facts.recovery = recovery(.red, [(.hrv, -0.5), (.sleep, -0.2)])
        facts.asleep = 6 * 3_600
        facts.next = "Push day"
        let sentence = TodaySentence.today(facts, hour: 8)
        XCTAssertEqual(sentence.title, "Take it easy.")
        XCTAssertEqual(sentence.detail, "Your HRV is below your usual range.")
    }

    func testAMediumScoreNamesOnlyALargeCause() {
        var facts = TodaySentence.Facts()
        facts.asleep = 7 * 3_600
        facts.recovery = recovery(.yellow, [(.hrv, 0.3), (.sleep, -0.1)])
        XCTAssertEqual(TodaySentence.today(facts, hour: 8).detail, "You slept 7h 00m.")
        facts.recovery = recovery(.yellow, [(.sleep, -0.2)])
        XCTAssertEqual(TodaySentence.today(facts, hour: 8).detail, "You slept less than usual.")
    }

    func testEveryCauseReadsAsWords() {
        for input in Recovery.Input.allCases {
            XCTAssertTrue(TodaySentence.causeText(input, past: false).hasSuffix("."), input.rawValue)
        }
        XCTAssertEqual(TodaySentence.causeText(.respiratoryRate, past: true), "Your breathing rate was above your usual range.")
    }

    func testEveningLooksBackOnTheDay() {
        var facts = TodaySentence.Facts()
        facts.recovery = recovery(.green)
        facts.done = ["Push day"]
        facts.strain = 11.2
        let sentence = TodaySentence.today(facts, hour: 20)
        XCTAssertEqual(sentence.title, "Good training day.")
        XCTAssertEqual(sentence.detail?.hasPrefix("Push day is done. Strain 11"), true)
        facts.recovery = recovery(.red, [(.sleepingHeartRate, -0.6)])
        XCTAssertEqual(TodaySentence.today(facts, hour: 20).detail, "Your sleeping heart rate is above your usual range.")
        // Without training the evening reads as the morning; food left stays in the Food panel.
        facts.done = []
        XCTAssertEqual(TodaySentence.today(facts, hour: 20).title, "\(ScoreSummary.bandTitle(.red)).")
    }

    func testWithoutAScoreItSaysWhatIsMissing() {
        var facts = TodaySentence.Facts()
        XCTAssertEqual(TodaySentence.today(facts, hour: 8), TodaySentence(title: "Nothing from your Watch yet today.", detail: nil))
        facts.waiting = .calibrating("Nights with your Watch", have: 3, need: 14)
        facts.hasWatchData = true
        facts.asleep = 7 * 3_600
        let sentence = TodaySentence.today(facts, hour: 8)
        XCTAssertEqual(sentence.title, "You slept 7h 00m.")
        XCTAssertEqual(sentence.detail, "Your first Recovery score comes after 14 nights with your Watch: 3 so far.")
    }

    func testAPastDayReadsAsPast() {
        var facts = TodaySentence.Facts()
        XCTAssertEqual(TodaySentence.past(facts).title, "No Watch data this day.")
        facts.hasWatchData = true
        XCTAssertEqual(TodaySentence.past(facts).title, "No night of sleep this day.")
        facts.asleep = 7 * 3_600
        facts.hrv = .above
        facts.recovery = recovery(.green)
        XCTAssertEqual(TodaySentence.past(facts),
                       TodaySentence(title: "You were well recovered.", detail: "You slept 7h 00m, and your HRV was above your usual range."))
        facts.recovery = recovery(.red, [(.hrv, -0.5)])
        XCTAssertEqual(TodaySentence.past(facts),
                       TodaySentence(title: "Recovery was low.", detail: "Your HRV was below your usual range."))
    }

    // MARK: Next and done

    private func next(_ splits: [LiftSplit], _ finished: [LiftWorkout], isLifting: Bool = false) -> TodayNext? {
        TodayNext.make(splits: splits, finished: finished, isLifting: isLifting, now: now, weekday: 2, calendar: calendar, locale: us)
    }

    func testNextIsTheSplitsWorkoutUntilTheWeekIsDone() throws {
        let push = split("Push", 0), pull = split("Pull", 1)
        XCTAssertEqual(next([push, pull], [])?.detail, "1 exercise · about 10 min · not done yet")
        let wednesday = session(push, at: TestCalendar.date(2026, 11, 25, 17))
        let offered = try XCTUnwrap(next([push, pull], [wednesday]))
        XCTAssertEqual(offered.split.name, "Pull")
        let thursday = session(pull, at: TestCalendar.date(2026, 11, 26, 17))
        XCTAssertNil(next([push, pull], [wednesday, thursday]))
        XCTAssertNil(next([], []))
    }

    func testNextWaitsDuringASessionAndAfterTodaysTraining() {
        let push = split("Push", 0), pull = split("Pull", 1)
        XCTAssertNil(next([push, pull], [], isLifting: true))
        XCTAssertNil(next([push, pull], [session(push, at: TestCalendar.date(2026, 11, 28, 9))]))
    }

    func testAStrengthWorkoutOverALiftSessionIsOneRow() {
        let push = split("Push", 0)
        let lift = session(push, at: TestCalendar.date(2026, 11, 28, 9))
        let strength = WorkoutRecord(activity: 50, start: TestCalendar.date(2026, 11, 28, 9, 5), end: TestCalendar.date(2026, 11, 28, 10, 5),
                                     activeEnergy: 300, fromWatch: true)
        let walk = WorkoutRecord(activity: WorkoutRecord.walking, start: TestCalendar.date(2026, 11, 28, 7), end: TestCalendar.date(2026, 11, 28, 7, 30),
                                 activeEnergy: 90, fromWatch: true)
        let rows = TodayDone.make(day: today, finished: [lift], workouts: [walk, strength], strain: nil, calendar: calendar, locale: us)
        XCTAssertEqual(rows.map(\.name), [Format.activity(WorkoutRecord.walking), "Push"])
        XCTAssertEqual(rows.last?.sub, "1 set · 60 min")
        let later = WorkoutRecord(activity: 50, start: TestCalendar.date(2026, 11, 28, 15), end: TestCalendar.date(2026, 11, 28, 16),
                                  activeEnergy: 300, fromWatch: true)
        XCTAssertEqual(TodayDone.make(day: today, finished: [lift], workouts: [later], strain: nil, calendar: calendar, locale: us).count, 2)
        XCTAssertTrue(TodayDone.make(day: today.adding(days: -1, calendar: calendar), finished: [lift], workouts: [], strain: nil,
                                     calendar: calendar, locale: us).isEmpty)
    }

    // MARK: Food and week

    private func food(_ eaten: Nutrients, entries: Int = 3, goal: Nutrients? = Nutrients(energy: 2_000, protein: 150)) -> FoodToday {
        FoodToday(eaten: eaten, entryCount: entries, goal: goal, maintenance: nil, bank: nil)
    }

    private func headline(_ food: FoodToday, isToday: Bool = true) -> String? {
        FoodHeadline.make(food, isToday: isToday, locale: us)?.text
    }

    func testFoodHeadlineCountsDownFromTheGoal() {
        XCTAssertEqual(headline(food(Nutrients(energy: 1_360, protein: 98))), "640 kcal and 52 g protein left")
        XCTAssertEqual(headline(food(Nutrients(energy: 1_360, protein: 160))), "640 kcal left, protein goal met")
        XCTAssertEqual(headline(food(Nutrients(energy: 2_200, protein: 130))), "200 kcal over your goal, 20 g protein left")
        XCTAssertEqual(headline(food(Nutrients(energy: 2_200, protein: 160))), "200 kcal over your goal")
        XCTAssertEqual(headline(food(Nutrients(energy: 1_500), goal: Nutrients(energy: 2_000))), "500 kcal left")
    }

    func testFoodHeadlineWithoutAGoalOrOnAPastDaySaysWhatWasEaten() {
        XCTAssertEqual(headline(food(Nutrients(energy: 900, protein: 60), goal: nil)), "900 kcal and 60 g protein eaten")
        XCTAssertEqual(headline(food(Nutrients(energy: 900, protein: 60)), isToday: false), "900 kcal and 60 g protein eaten")
        XCTAssertNil(headline(food(Nutrients(), entries: 0, goal: nil)))
        XCTAssertNil(headline(food(Nutrients(), entries: 0), isToday: false))
    }

    func testWeekLineCountsThisWeekOnly() {
        let push = split("Push", 0)
        let foodDays: Set<Day> = [today, today.adding(days: -1, calendar: calendar), today.adding(days: -6, calendar: calendar)]
        let lifts = [session(push, at: TestCalendar.date(2026, 11, 25, 17)), session(push, at: TestCalendar.date(2026, 11, 20, 17))]
        XCTAssertEqual(WeekLine.text(history: [], foodDays: foodDays, finishedLifts: lifts, splitCount: 2, now: now, weekday: 2, calendar: calendar),
                       "Food 2 of 7 days · lifts 1 of 2")
        XCTAssertEqual(WeekLine.text(history: [], foodDays: [], finishedLifts: lifts, splitCount: 0, now: now, weekday: 2, calendar: calendar),
                       "Food 0 of 7 days · lifts 1")
    }

    // MARK: Page

    private func model(_ history: [DailyInputs], day: Day? = nil) -> TodayModel {
        TodayModel.make(history: history, profile: Profile(birthday: nil, sex: nil), day: day ?? today, now: now, sleepTarget: 8 * 3_600,
                        food: .empty, splits: [split("Push", 0)], calendar: calendar, locale: us)
    }

    func testOverviewWaitsForScoresAndKeepsPastDaysRetrospective() {
        let empty = model([])
        XCTAssertFalse(empty.hasScores)
        XCTAssertFalse(empty.hasHistory)
        XCTAssertFalse(empty.prioritizesLift(resting: false), "No evening lift prompt")
        let past = model([], day: today.adding(days: -1, calendar: calendar))
        XCTAssertFalse(past.prioritizesLift(resting: false))
        XCTAssertEqual(past.recoveryHeading(resting: true), past.sentence.title)
    }

    func testLiftPriorityRespectsRestAndRecovery() {
        var morning = TodayModel.make(history: [], profile: Profile(birthday: nil, sex: nil), day: today,
                                      now: TestCalendar.date(2026, 11, 28, 8), sleepTarget: 28_800,
                                      food: .empty, splits: [split("Push", 0)], calendar: calendar, locale: us)
        XCTAssertTrue(morning.prioritizesLift(resting: false))
        XCTAssertFalse(morning.prioritizesLift(resting: true))
        XCTAssertEqual(morning.recoveryHeading(resting: true), "Rest mode is on")
        morning.plan = TodayPlan.make(recovery: recovery(.red), hardDays: [])
        XCTAssertFalse(morning.prioritizesLift(resting: false))
        XCTAssertNotNil(morning.next)
    }

    func testFocusUsesHistoryAndOnlyOffersScheduledTraining() {
        let morning = TodayModel.make(history: [], profile: Profile(), day: today,
                                      now: TestCalendar.date(2026, 11, 28, 8), sleepTarget: 28_800,
                                      food: .empty, splits: [split("Push", 0)], weekPlan: WeekPlan(liftDays: [1]),
                                      weekday: 2, calendar: calendar, locale: us)
        XCTAssertEqual(DayFocus.greeting(hour: morning.hour), "Good morning")
        XCTAssertEqual(DayFocus.choose(morning, live: false, setup: false, resting: false, usual: true), .meal)
        XCTAssertEqual(DayFocus.choose(morning, live: true, setup: true, resting: true, usual: true), .resume)
        XCTAssertEqual(DayFocus.choose(morning, live: false, setup: true, resting: false, usual: true), .connect)
        XCTAssertEqual(DayFocus.choose(morning, live: false, setup: false, resting: true, usual: true), .rest)
        let past = model([], day: today.adding(days: -1, calendar: calendar))
        XCTAssertEqual(DayFocus.choose(past, live: true, setup: true, resting: true, usual: true), .journal)
        XCTAssertNil(DayFocus.comparison(asleep: 25_200, earlier: [25_200, 28_800]))
        XCTAssertNil(DayFocus.comparison(asleep: nil, earlier: [25_200, 28_800, 27_000]))
        XCTAssertEqual(DayFocus.comparison(asleep: 28_800, earlier: [25_200, 28_800, 27_000]),
                       "You slept 30 min more than your 3-night average.")
    }

    func testWatchValuesSayWhereYouUsuallySit() throws {
        let history = (0...20).map { (back: Int) -> DailyInputs in
            let waking: [HeartRateMinute] = back == 0 ? [HeartRateMinute(minute: 600, bpm: 70)] : []
            let heartRate = 50 + Double(back % 5), steps = 8_000 + Double(back % 4) * 500
            return storedDay(today.adding(days: -back, calendar: calendar), sleepingHeartRate: heartRate, waking: waking, steps: steps)
        }
        let tiles = model(history).watch
        XCTAssertEqual(tiles.map(\.label), ["Heart rate", "Sleeping heart rate", "Steps"])
        XCTAssertTrue(tiles[1].sub.hasPrefix("Your usual 5"), tiles[1].sub)
        XCTAssertEqual(tiles[1].trend.count, 7)
        // A short history has no usual yet.
        XCTAssertEqual(model(Array(history.prefix(5))).watch[1].sub, "While you slept")
    }

    // MARK: Score weeks

    /// Scores for the days `back` days before today, from a table of offsets.
    private func scoreWeek(_ scores: [Int: Double], day: Day? = nil, partial: Bool = false) -> ScoreWeek {
        let day = day ?? today
        return ScoreWeek.make(.recovery, day: day, partial: partial, calendar: calendar) { shown in
            let back = calendar.dateComponents([.day], from: shown.start(calendar: calendar), to: day.start(calendar: calendar)).day ?? 0
            return scores[back]
        }
    }

    func testScoreWeekKeepsTheLastSevenDaysAndLeavesOutMissingOnes() {
        var scores = Dictionary(uniqueKeysWithValues: (0...70).map { ($0, 50 + Double($0 % 5)) })
        scores[3] = nil
        let week = scoreWeek(scores)
        XCTAssertEqual(week.first, today.adding(days: -6, calendar: calendar))
        XCTAssertEqual(week.last, today)
        XCTAssertEqual(week.values.map(\.day), [6, 5, 4, 2, 1, 0].map { today.adding(days: -$0, calendar: calendar) })
        XCTAssertEqual(week.values.last?.value, 50)
    }

    func testScoreWeekUsualRangeComesFromTheDaysBefore() throws {
        let scores = Dictionary(uniqueKeysWithValues: (0...70).map { ($0, $0 == 0 ? 99 : 50 + Double($0 % 5)) })
        let week = scoreWeek(scores)
        let before = (1...UsualRange.days).map { DayValue(day: today.adding(days: -$0, calendar: calendar), value: 50 + Double($0 % 5)) }
        let usual = try XCTUnwrap(week.usual)
        XCTAssertEqual(usual, UsualRange.make(before.reversed(), before: today, calendar: calendar))
        XCTAssertEqual(week.place, .above)
    }

    func testScoreWeekHasNoUsualRangeOrPlaceTooEarly() {
        let short = scoreWeek(Dictionary(uniqueKeysWithValues: (0...10).map { ($0, 50 + Double($0 % 5)) }))
        XCTAssertNil(short.usual)
        XCTAssertNil(short.place)
        XCTAssertEqual(short.values.count, 7)
        // Without a score on the shown day there is nothing to place.
        let noToday = scoreWeek(Dictionary(uniqueKeysWithValues: (1...70).map { ($0, 50 + Double($0 % 5)) }))
        XCTAssertNotNil(noToday.usual)
        XCTAssertNil(noToday.place)
    }

    /// Today's Strain is still adding up: a morning's low value isn't "below your usual".
    func testAPartialDayIsNotPlaced() {
        let scores = Dictionary(uniqueKeysWithValues: (0...70).map { ($0, $0 == 0 ? 1 : 50 + Double($0 % 5)) })
        XCTAssertEqual(scoreWeek(scores).place, .below)
        let partial = scoreWeek(scores, partial: true)
        XCTAssertNotNil(partial.usual)
        XCTAssertNil(partial.place)
        XCTAssertEqual(partial.values.last?.value, 1)
    }

    func testOnlyTodaysStrainIsPartial() {
        XCTAssertEqual(model([]).weeks.map(\.partial), [false, true, false])
        XCTAssertEqual(model([], day: today.adding(days: -2, calendar: calendar)).weeks.map(\.partial), [false, false, false])
    }

    func testTodayCarriesAWeekForEachScore() {
        XCTAssertEqual(model([]).weeks.map(\.kind), [.recovery, .strain, .sleep])
        XCTAssertTrue(model([]).weeks.allSatisfy { $0.values.isEmpty && $0.usual == nil })
    }

    func testSpokenScoreSaysWhereItSits() {
        let score = ScoreSummary(kind: .recovery, isReady: true, fraction: 0.64, text: "64", unit: "", sub: "▲ High", tone: .band(.green))
        // Today's 52 is the middle of the days before.
        let scores = Dictionary(uniqueKeysWithValues: (0...70).map { ($0, $0 == 0 ? 52 : 50 + Double($0 % 5)) })
        XCTAssertEqual(ScoreCharts.spoken(score, scoreWeek(scores)), "Recovery, 64, High, in your usual")
        let strain = ScoreSummary(kind: .strain, isReady: true, fraction: 0.46, text: "9.7", unit: "of 21", sub: "Run 8.0", tone: .strain)
        XCTAssertEqual(ScoreCharts.spoken(strain, nil), "Strain, 9.7 of 21, Run 8.0")
    }

    func testAPastDayLeavesOutWhatIsNextAndTheWeek() {
        let past = model([], day: today.adding(days: -2, calendar: calendar))
        XCTAssertFalse(past.isToday)
        XCTAssertNil(past.next)
        XCTAssertNil(past.week)
        XCTAssertTrue(past.learning.isEmpty)
        XCTAssertEqual(past.sentence.title, "No Watch data this day.")
        let current = model([])
        XCTAssertEqual(current.next?.split.name, "Push")
        XCTAssertNotNil(current.week)
    }

    // MARK: Session on the tab bar

    func testRunningSessionShowsItsRestThenItsMinutes() {
        let running = LiftWorkout(startedAt: now.addingTimeInterval(-9 * 60), splitName: "Push day")
        XCTAssertEqual(LiftText.running(running, restLeft: 83.4, now: now), "Push day · rest 1:24")
        XCTAssertEqual(LiftText.running(running, restLeft: 0, now: now), "Push day · 9 min")
        XCTAssertEqual(LiftText.running(LiftWorkout(startedAt: now), restLeft: 0, now: now), "Lift session · 1 min")
    }

    // MARK: Way back

    /// Food on each of the `count` days ending `last` days ago.
    private func foodDays(_ count: Int, endingDaysAgo last: Int) -> Set<Day> {
        Set((0..<count).map { today.adding(days: -(last + $0), calendar: calendar) })
    }

    private func wayBack(food: Set<Day> = [], weighIns: [Day] = [], hiddenUntil: Day? = nil) -> WayBack? {
        WayBack.find(foodDays: food, weighIns: weighIns, hiddenUntil: hiddenUntil, today: today, calendar: calendar)
    }

    func testWayBackOffersFoodAfterThreeEmptyDays() {
        XCTAssertEqual(wayBack(food: foodDays(10, endingDaysAgo: 4))?.lastFood, today.adding(days: -4, calendar: calendar))
        XCTAssertNil(wayBack(food: foodDays(10, endingDaysAgo: 3)), "only two empty days")
        XCTAssertNil(wayBack(food: foodDays(10, endingDaysAgo: 4).union([today])), "food logged today")
        XCTAssertNil(wayBack(food: foodDays(6, endingDaysAgo: 4)), "a new install never sees it")
        XCTAssertNil(wayBack())
    }

    func testWayBackOffersAWeighInAfterSevenEmptyDays() {
        let back = wayBack(weighIns: [today.adding(days: -20, calendar: calendar), today.adding(days: -8, calendar: calendar)])
        XCTAssertEqual(back?.lastWeighIn, today.adding(days: -8, calendar: calendar))
        XCTAssertNil(back?.lastFood)
        XCTAssertNil(wayBack(weighIns: [today.adding(days: -7, calendar: calendar)]))
        // One weigh-in is enough to have logged before.
        XCTAssertNotNil(wayBack(food: foodDays(3, endingDaysAgo: 9), weighIns: [today.adding(days: -9, calendar: calendar)]))
    }

    func testNotNowHidesTheWayBackForAWeek() {
        let food = foodDays(10, endingDaysAgo: 5)
        XCTAssertNil(wayBack(food: food, hiddenUntil: today.adding(days: 1, calendar: calendar)))
        XCTAssertNotNil(wayBack(food: food, hiddenUntil: today))
        XCTAssertEqual(WayBack.quietDays, 7)
    }

    func testWayBackSaysWhenYouLastLogged() {
        let wednesday = Day(year: 2026, month: 12, day: 2)
        let back = WayBack(lastFood: Day(year: 2026, month: 11, day: 27), lastWeighIn: Day(year: 2026, month: 11, day: 23))
        XCTAssertEqual(back.when(today: wednesday, calendar: calendar, locale: us), "Last food Fri, Nov 27 · weigh-in Mon, Nov 23")
        XCTAssertEqual(WayBack(lastFood: nil, lastWeighIn: Day(year: 2026, month: 11, day: 23)).when(today: wednesday, calendar: calendar, locale: us),
                       "Last weigh-in Mon, Nov 23")
    }

    func testWayBackLooksForTheMealOfTheTimeOfDayFirst() {
        XCTAssertEqual(WayBack.slots(at: TestCalendar.date(2026, 12, 2, 8), calendar: calendar), [.breakfast])
        XCTAssertEqual(WayBack.slots(at: TestCalendar.date(2026, 12, 2, 13), calendar: calendar), [.lunch, .breakfast])
        XCTAssertEqual(WayBack.slots(at: TestCalendar.date(2026, 12, 2, 22), calendar: calendar), [.dinner, .lunch, .breakfast])
    }

    // MARK: Felt

    func testFeltShowsTheDaysLatestMoodInItsWords() {
        let morning = TestCalendar.date(2026, 11, 28, 8, 10)
        let moment = MoodLog(time: morning, kind: .momentary, valence: 0.5, feeling: .pleasant, labels: ["calm", "content"])
        let earlier = MoodLog(time: morning.addingTimeInterval(-3_600), kind: .momentary, valence: -0.5, feeling: .unpleasant, labels: [])
        XCTAssertEqual(FeltLine.make([moment, earlier], calendar: calendar),
                       FeltLine(sub: "Logged 08:10 in Health · calm, content", value: "Pleasant"))
        let day = MoodLog(time: TestCalendar.date(2026, 11, 28, 21), kind: .daily, valence: -0.1, feeling: .neutral, labels: [])
        XCTAssertEqual(FeltLine.make([day], calendar: calendar), FeltLine(sub: "Your day, logged 21:00 in Health", value: "Neutral"))
        XCTAssertNil(FeltLine.make([], calendar: calendar))
        XCTAssertNil(FeltLine.make(nil, calendar: calendar), "a day stored before moods were read")
    }

    // MARK: Plan

    func testPlanFollowsRecoveryAndNamesTheWeeksHarderDays() {
        XCTAssertEqual(TodayPlan.make(recovery: recovery(.green), hardDays: [], calendar: calendar, locale: us),
                       TodayPlan(band: .green, title: "A hard session fits", sub: "Recovery 50 is high."))
        XCTAssertEqual(TodayPlan.make(recovery: recovery(.red), hardDays: [], calendar: calendar, locale: us).title, "Rest counts today")
        // The week starts Monday Nov 23; Tue and Thu went above the usual range, Sunday the 22nd is last week.
        let values = [(22, 15.0), (23, 8.0), (24, 14.5), (25, 9.0), (26, 13.9), (27, 7.0), (28, 16.0)].map {
            DayValue(day: Day(year: 2026, month: 11, day: $0.0), value: $0.1)
        }
        let week = ScoreWeek(kind: .strain, first: values[0].day, last: today, values: values, usual: UsualRange(low: 6, high: 12), partial: true)
        let hard = TodayPlan.hardDays(week, today: today, weekday: 2, calendar: calendar)
        XCTAssertEqual(hard, [Day(year: 2026, month: 11, day: 24), Day(year: 2026, month: 11, day: 26)])
        XCTAssertEqual(TodayPlan.make(recovery: recovery(.yellow), hardDays: hard, calendar: calendar, locale: us).sub,
                       "Recovery 50 is medium. 2 days this week were harder than your usual (Tue, Thu).")
        XCTAssertEqual(TodayPlan.make(recovery: recovery(.yellow), hardDays: [hard[0]], calendar: calendar, locale: us).sub,
                       "Recovery 50 is medium. 1 day this week was harder than your usual (Tue).")
        let unknown = ScoreWeek(kind: .strain, first: values[0].day, last: today, values: values, usual: nil, partial: true)
        XCTAssertEqual(TodayPlan.hardDays(unknown, today: today, weekday: 2, calendar: calendar), [])
    }

    func testPlanAimsForAStrainFromYourUsualRange() {
        let usual = UsualRange(low: 6, high: 12)
        XCTAssertEqual(TodayPlan.aim(.green, usual: usual, soFar: nil, locale: us), "Strain to aim for: 9.0–12.0")
        XCTAssertEqual(TodayPlan.aim(.green, usual: usual, soFar: 4.2, locale: us), "Strain to aim for: 9.0–12.0 · 4.2 so far")
        XCTAssertEqual(TodayPlan.aim(.yellow, usual: usual, soFar: 7, locale: us), "Strain to aim for: 6.0–9.0 · 7.0 so far, in it")
        XCTAssertEqual(TodayPlan.aim(.yellow, usual: usual, soFar: 9.7, locale: us), "Strain to aim for: 6.0–9.0 · 9.7 so far, past it")
        XCTAssertEqual(TodayPlan.aim(.red, usual: usual, soFar: 3.1, locale: us), "Strain to aim for: under 6.0 · 3.1 so far")
        XCTAssertNil(TodayPlan.aim(.red, usual: UsualRange(low: 0, high: 8), soFar: 3, locale: us), "no aim under 0")
        XCTAssertNil(TodayPlan.aim(.green, usual: nil, soFar: 3, locale: us), "not before Strain has a usual range")
        XCTAssertEqual(TodayPlan.make(recovery: recovery(.yellow), hardDays: [], usual: usual, strain: 7, calendar: calendar, locale: us).aim,
                       "Strain to aim for: 6.0–9.0 · 7.0 so far, in it")
    }

    func testTheEveningSaysWhenCaffeineEndedAgainstBedtime() {
        let last = TestCalendar.date(2026, 11, 28, 15, 50)
        let bed = TestCalendar.date(2026, 11, 28, 22, 45)
        XCTAssertEqual(TodayModel.caffeineWords(last: last, total: 290, inBed: bed, calendar: calendar),
                       "Last caffeine 15:50, 6h 55m before bed · 290\u{00A0}mg today")
        XCTAssertEqual(TodayModel.caffeineWords(last: bed.addingTimeInterval(600), total: 80, inBed: bed, calendar: calendar),
                       "Last caffeine 22:55 · 80\u{00A0}mg today")
    }
}
