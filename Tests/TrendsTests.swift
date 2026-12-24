import XCTest
@testable import FlowState

final class TrendsTests: XCTestCase {
    private let us = Locale(identifier: "en_US")
    private let calendar = TestCalendar.utc
    private let today = Day(year: 2026, month: 11, day: 29)

    private func day(_ month: Int, _ day: Int) -> Day { Day(year: 2026, month: month, day: day) }

    private func reading(_ kilograms: Double, _ day: Int, unit: MassUnit = .kg) -> WeightReading {
        let date = TestCalendar.date(2026, 11, day, 7)
        return WeightReading(id: UUID(), day: self.day(11, day), kilograms: kilograms, enteredUnit: unit, measuredAt: date,
                             revision: 1, healthRevision: nil)
    }

    private func make(units: Units = Units()) -> TrendsModel {
        let history = [
            storedDay(day(10, 1), steps: 5000),
            storedDay(day(11, 26), steps: 8000),
            storedDay(day(11, 28), sleep: night(start: TestCalendar.date(2026, 11, 27, 23), asleepHours: 7.5), rmssd: 50, series: 2,
                      sleepingHeartRate: 52, steps: 9000),
            storedDay(day(11, 29), rmssd: 60, series: 2, steps: 4000),
        ]
        return TrendsModel.make(history: history, readings: [reading(80, 22, unit: .lb), reading(79, 28, unit: .lb)],
                                eaten: [day(11, 27): Nutrients(energy: 2100, protein: 120), day(11, 29): Nutrients(energy: 900)], profile: Profile(), today: today, units: units, calendar: calendar)
    }

    func testWeeklyComparisonExcludesTodayAndRequiresFourReadingsOnBothSides() throws {
        let values = (0...14).map { offset -> DayValue in
            let value: Double = offset == 0 ? 1 : offset <= 7 ? 7.5 : 7
            return DayValue(day: today.adding(days: -offset, calendar: calendar), value: value)
        }.reversed()
        let model = TrendsModel(today: today, units: [.steps: ""], series: [
            .sleep: Array(values), .steps: Array(values.dropFirst(4)), .strain: Array(values.suffix(4))
        ])
        let sleep = try XCTUnwrap(model.comparison(.sleep, calendar: calendar, locale: us))
        XCTAssertEqual(sleep.average, "7h 30m")
        XCTAssertEqual(sleep.change, "+30m")
        XCTAssertEqual(sleep.values.count, 7)
        XCTAssertEqual(sleep.values.last?.day, day(11, 28))
        XCTAssertNil(model.comparison(.steps, calendar: calendar)?.change)
        XCTAssertNil(model.comparison(.strain, calendar: calendar)?.change)
        XCTAssertNil(model.comparison(.recovery, calendar: calendar))
    }

    func testMissingDaysAreLeftOutAndTotalsEndYesterday() {
        let model = make()
        XCTAssertEqual(model.series[.hrv]?.map(\.day), [day(11, 28), day(11, 29)])
        XCTAssertEqual(model.series[.hrv]?.last?.value ?? 0, 60, accuracy: 1e-9)
        XCTAssertEqual(model.series[.sleepingHeartRate]?.map(\.value), [52])
        XCTAssertEqual(model.series[.sleep]?.map(\.value), [7.5])
        XCTAssertEqual(model.series[.steps]?.map(\.day), [day(10, 1), day(11, 26), day(11, 28)])
        XCTAssertEqual(model.series[.calories]?.map(\.day), [day(11, 27)])
        XCTAssertEqual(model.series[.protein]?.map(\.value), [120])
        XCTAssertEqual(model.series[.recovery], [])
    }

    func testSummaryCoversTheRange() {
        let model = make()
        let hrv = model.summary(.hrv, .week, calendar: calendar, locale: us)
        XCTAssertEqual([hrv.average, hrv.low, hrv.high], ["55", "50", "60"])
        XCTAssertNil(hrv.outside)

        let steps = model.summary(.steps, .week, calendar: calendar, locale: us)
        XCTAssertEqual(steps.average, "8,500")
        XCTAssertEqual(model.summary(.steps, .month, calendar: calendar, locale: us).values.count, 2)
        XCTAssertEqual(model.summary(.steps, .quarter, calendar: calendar, locale: us).values.count, 3)

        XCTAssertEqual(model.summary(.sleep, .week, calendar: calendar, locale: us).average, "7h 30m")
        XCTAssertNil(model.summary(.recovery, .month, calendar: calendar, locale: us).average)
    }

    func testWeightReadsInTheLatestUnitAsTheSevenDayMean() throws {
        let model = make()
        XCTAssertEqual(model.units[.weight], "lb")
        let weight = try XCTUnwrap(model.series[.weight])
        XCTAssertEqual(weight.map(\.day), [day(11, 22), day(11, 28)])
        XCTAssertEqual(weight[1].value, 79.5 * MassUnit.poundsPerKilogram, accuracy: 1e-9)
        XCTAssertEqual(model.summary(.weight, .week, calendar: calendar, locale: us).average, "175.3")
    }

    func testCaloriesReadInTheEnergyUnit() {
        XCTAssertEqual(make().units[.calories], "kcal")
        XCTAssertEqual(make().series[.calories]?.map(\.value), [2_100])
        let kilojoules = make(units: Units(energy: .kJ))
        XCTAssertEqual(kilojoules.units[.calories], "kJ")
        XCTAssertEqual(kilojoules.series[.calories]?.first?.value ?? 0, 8_786.4, accuracy: 1e-6)
    }

    func testWording() {
        let none = TrendsModel(today: day(11, 28), units: [:], series: [:])
        XCTAssertEqual(none.empty(.recovery, .week), "Wear your Watch to bed: your first Recovery score comes after 14 nights.")
        XCTAssertEqual(none.empty(.weight, .month), "Log your weight on Body and it shows up here.")
        XCTAssertEqual(make().empty(.weight, .week), "Nothing in the last 7 days. Try 3 months.")
        XCTAssertEqual(TrendsModel.text(.strain, 11.62, locale: us), "11.6")
        XCTAssertEqual(TrendsModel.text(.calories, 2140.4, locale: us), "2,140")
        XCTAssertEqual(TrendsModel.tone(.sleepingHeartRate), .heart)
        XCTAssertEqual(TrendsModel.tone(.sleep), .sleep)
        XCTAssertEqual(TrendsModel.tone(.calories), .food)
        XCTAssertEqual(TrendsModel.Metric.allCases.filter(\.isDailyTotal), [.steps, .strain, .calories, .protein])
        XCTAssertEqual(Set(TrendsModel.Group.allCases.flatMap(\.metrics)), Set(TrendsModel.Metric.allCases))
    }

    func testStepsCountTheDaysAt7000OrMore() {
        XCTAssertEqual(TrendsModel.stepsMark([6_999, 7_000, 12_400], locale: us),
                       "7,000 or more on 2 of 3 days: in a 2025 review, the risk of death fell little past that.")
        XCTAssertEqual(TrendsModel.stepsMark([8_000], locale: us),
                       "7,000 or more on 1 of 1 day: in a 2025 review, the risk of death fell little past that.")
    }

    func testAnOlderValuePointsToTheYear() {
        let model = TrendsModel(today: today, days: 365, units: [:], series: [.weight: [DayValue(day: day(3, 1), value: 80)]])
        XCTAssertEqual(model.empty(.weight, .quarter, calendar: calendar), "Nothing in the last 3 months. Try 1 year.")
        XCTAssertEqual(model.summary(.weight, .year, calendar: calendar, locale: us).values.count, 1)
    }

    func testFooterCountsTheDaysOutsideYourUsual() {
        let values = [(26, 50.0), (27, 40), (28, 49)].map { DayValue(day: day(11, $0.0), value: $0.1) }
        let model = TrendsModel(today: today, units: [.hrv: "ms", .steps: ""], series: [.hrv: values, .steps: values],
                                usual: [.hrv: UsualRange(low: 42, high: 55)])
        XCTAssertEqual(model.footer(model.summary(.hrv, .week, calendar: calendar, locale: us)),
                       "Average 46 ms over 3 days · 1 outside your usual.\nLowest 40, highest 50.")
        XCTAssertEqual(model.footer(model.summary(.steps, .week, calendar: calendar, locale: us), locale: us),
                       "Average 46 over 3 days.\nLowest 40, highest 50. Ends yesterday, the last full day.\n"
                       + "7,000 or more on 0 of 3 days: in a 2025 review, the risk of death fell little past that.")
        XCTAssertEqual(model.words(.hrv, 49, locale: us), "in your usual 42–55")
        XCTAssertEqual(model.words(.hrv, 40, locale: us), "below your usual 42–55")
        XCTAssertNil(model.words(.steps, 40, locale: us))
        XCTAssertNil(model.footer(model.summary(.weight, .week, calendar: calendar, locale: us)))
    }

    func testDomainPadsAndStaysAtOrAboveZero() {
        let cases: [(values: [Double], low: Double, high: Double)] = [([35, 57], 31.7, 60.3), ([0.2, 0.4], 0, 0.9), ([-1, 1], -1.5, 1.5), ([], 0, 1)]
        for (values, low, high) in cases {
            let domain = UsualChart.domain(values)
            XCTAssertEqual(domain.lowerBound, low, accuracy: 1e-9)
            XCTAssertEqual(domain.upperBound, high, accuracy: 1e-9)
        }
    }

    func testAMonthOfScoresCountsItsDays() {
        let values = [day(11, 2): 70.0, day(11, 3): 50, day(11, 4): 30]
        let bands: [Day: Recovery.Band] = [day(11, 2): .green, day(11, 3): .yellow, day(11, 4): .red]
        XCTAssertEqual(ScoreMonth.summary(.recovery, values: values, bands: bands, calendar: calendar, locale: us), "1 high, 1 medium, 1 low.")
        XCTAssertEqual(ScoreMonth.summary(.sleep, values: [day(11, 2): 78, day(11, 3): 82], bands: [:], calendar: calendar, locale: us),
                       "Average 80 over 2 nights.")
        XCTAssertEqual(ScoreMonth.summary(.strain, values: [day(11, 2): 8, day(11, 3): 12.4], bands: [:], calendar: calendar, locale: us),
                       "Average 10.2; hardest Nov 3, 12.4.")
        XCTAssertEqual(ScoreMonth.summary(.strain, values: [:], bands: [:], calendar: calendar, locale: us), "No Strain this month yet.")
        let month = ScoreMonth.make(containing: today, kind: .sleep, history: [], profile: Profile(), sleepTarget: 8 * 3_600, weekday: 2,
                                    today: today, calendar: calendar, locale: us)
        XCTAssertEqual(month.grid.first, day(11, 1))
        XCTAssertTrue(month.values.isEmpty)
    }

    func testAMonthInReviewAddsUpItsNightsRunsSessionsAndWeight() {
        let november = (1...30).map { date -> DailyInputs in
            let current = self.day(11, date)
            let start = current.start(calendar: calendar).addingTimeInterval(-3_600)
            let runs = [10: 5_000.0, 20: 12_000.0][date].map { metres in
                [WorkoutRecord(activity: WorkoutRecord.running, start: start.addingTimeInterval(18 * 3_600),
                               end: start.addingTimeInterval(19 * 3_600), activeEnergy: nil, fromWatch: true, distance: metres)]
            } ?? []
            return storedDay(current, sleep: night(start: start, asleepHours: date == 14 ? 8.5 : 7), workouts: runs)
        }
        func session(_ month: Int, _ date: Int, _ name: String) -> LiftWorkout {
            let start = TestCalendar.date(2026, month, date, 18)
            return LiftWorkout(startedAt: start, endedAt: start.addingTimeInterval(3_000),
                               exercises: [LiftExercise(name: name, loadMode: .total, sets: [LiftSet(reps: 5, load: 100, completedAt: start)])])
        }
        let lifts = [session(10, 30, "Squat"), session(11, 3, "Bench press"), session(11, 17, "Deadlift")]
        let review = MonthReview.make(containing: day(11, 12), history: november, lifts: lifts,
                                      weights: [reading(80, 2), reading(78.5, 28)], profile: Profile(), sleepTarget: 8 * 3_600,
                                      units: Units(), massUnit: .kg, calendar: calendar, locale: us)
        XCTAssertEqual(review.title, "November 2026")
        XCTAssertEqual(review.sub, "30 days, 30 nights with your Watch")
        let lines = Dictionary(uniqueKeysWithValues: review.lines.map { ($0.label, $0) })
        XCTAssertEqual(lines["Best night"]?.sub.hasPrefix("Nov 14"), true)
        XCTAssertEqual(lines["Running"]?.value, Units().distanceText(17_000, digits: 1, locale: us))
        XCTAssertEqual(lines["Running"]?.sub.hasPrefix("2 runs · longest "), true)
        XCTAssertEqual(lines["Lifting"]?.sub, "2 sessions")
        XCTAssertEqual(lines["Lifting"]?.value, "2")
        XCTAssertEqual(lines["Weight"]?.value, "\(Format.minus)1.5")
        XCTAssertEqual(MonthReview.weightChange([reading(80, 2)], first: day(11, 1), last: day(11, 30), calendar: calendar), nil,
                       "a weigh-in at one end only")
        XCTAssertTrue(ScoreMonthPanel.isFinished(day(11, 1), today: day(12, 6)))
        XCTAssertFalse(ScoreMonthPanel.isFinished(day(12, 1), today: day(12, 6)))
    }

    func testAYearInReviewCountsUpToYesterday() {
        let november = (1...30).map { date -> DailyInputs in
            let current = self.day(11, date)
            let start = current.start(calendar: calendar).addingTimeInterval(-3_600)
            let runs = [10: 5_000.0, 20: 21_300.0][date].map { metres in
                [WorkoutRecord(activity: WorkoutRecord.running, start: start.addingTimeInterval(18 * 3_600),
                               end: start.addingTimeInterval(19 * 3_600), activeEnergy: nil, fromWatch: true, distance: metres)]
            } ?? []
            return storedDay(current, sleep: night(start: start, asleepHours: date == 14 ? 8.5 : 7), workouts: runs)
        }
        let start = TestCalendar.date(2026, 3, 4, 18)
        let lift = LiftWorkout(startedAt: start, endedAt: start.addingTimeInterval(3_000),
                               exercises: [LiftExercise(name: "Squat", loadMode: .total, sets: [LiftSet(reps: 5, load: 100, completedAt: start)])])
        let review = YearReview.make(year: 2026, today: day(12, 7), history: november, lifts: [lift],
                                     weights: [reading(80, 2), reading(78.5, 28)], profile: Profile(), units: Units(), massUnit: .kg,
                                     calendar: calendar, locale: us)
        XCTAssertEqual(review.title, "2026 so far")
        XCTAssertEqual(review.sub, "340 days, 30 nights with your Watch")
        XCTAssertEqual(review.months.count, 12)
        XCTAssertEqual(review.months[5].name, "June")
        let lines = Dictionary(uniqueKeysWithValues: review.lines.map { ($0.label, $0) })
        XCTAssertEqual(lines["Running"]?.sub, "2 runs · longest \(Units().distanceText(21_300, digits: 1, locale: us)) \(Units().distanceName) on Nov 20")
        XCTAssertEqual(lines["Lifting"]?.sub, "1 session")
        XCTAssertEqual(lines["Sleep"]?.value, Format.hoursMinutes((29 * 7 + 8.5) / 30 * 3_600))
        XCTAssertNil(lines["Weight"], "the year's first week has no weigh-in")
        XCTAssertEqual(review.empty, "Nothing to add up yet. Your year counts up to yesterday.")
        XCTAssertEqual(YearReview.offered(today: Day(year: 2027, month: 1, day: 5)), 2026)
        XCTAssertEqual(YearReview.offered(today: day(12, 7)), 2026)
    }

    // MARK: How you felt

    private func mood(_ day: Day, _ hour: Int, _ feeling: MoodLog.Feeling, kind: MoodLog.Kind = .momentary,
                      labels: [String] = []) -> MoodLog {
        MoodLog(time: TestCalendar.date(day.year, day.month, day.day, hour), kind: kind, valence: Double(feeling.rawValue - 4) / 3,
                feeling: feeling, labels: labels)
    }

    func testMoodDaysKeepEachLoggedDaysDecidingFeeling() throws {
        let early = day(10, 31)
        let history = ScoreHistory([
            storedDay(day(10, 30), moods: [mood(day(10, 30), 9, .veryUnpleasant)]),
            storedDay(early, moods: [mood(early, 9, .pleasant)]),
            storedDay(day(11, 20), moods: [mood(day(11, 20), 21, .slightlyUnpleasant, kind: .daily), mood(day(11, 20), 22, .pleasant)]),
            storedDay(day(11, 28), moods: [mood(day(11, 28), 8, .pleasant, labels: ["calm", "content", "grateful", "happy"])]),
            storedDay(today, moods: [mood(today, 8, .slightlyPleasant)]),
            storedDay(day(11, 27)),
        ], calendar: calendar)
        let moods = try XCTUnwrap(MoodDays.make(history: history, today: today))
        XCTAssertEqual(moods.first, early, "30 days ending today")
        XCTAssertEqual(moods.points.map(\.day), [early, day(11, 20), day(11, 28), today], "days without a log are left out")
        XCTAssertEqual(moods.points[1].feeling, .slightlyUnpleasant, "the day's mood speaks over a later moment, as for Low mood")
        XCTAssertEqual(moods.lowDays, 1)
        XCTAssertEqual(moods.middle, .slightlyPleasant)
        XCTAssertEqual(moods.headline, "Usually slightly pleasant · 4 of 30 days logged")
        XCTAssertEqual(MoodDays.words(moods.points[2]), "Pleasant · calm, content, grateful")
        XCTAssertNil(MoodDays.make(history: ScoreHistory([storedDay(today)], calendar: calendar), today: today))
    }
}
