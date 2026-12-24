import XCTest
@testable import FlowState

final class SleepScoreTests: XCTestCase {
    private let calendar = TestCalendar.utc
    private let today = Day(year: 2026, month: 11, day: 28)
    private let thirty = Profile(birthday: Day(year: 1996, month: 6, day: 1), sex: .male)

    /// `count` prior nights from 23:00, `hours` asleep; the night before today also had a nap.
    private func prior(_ count: Int, hours: Double = 7, napSeconds: Double = 0) -> [DailyInputs] {
        (1...count).map { offset in
            let day = today.adding(days: -offset, calendar: calendar)
            let start = day.adding(days: -1, calendar: calendar).start(calendar: calendar).addingTimeInterval(23 * 3_600)
            return storedDay(day, sleep: night(start: start, asleepHours: hours), napSeconds: offset == 1 ? napSeconds : 0)
        }
    }

    private func tonight(hours: Double = 9, awakeMinutes: Double = 40, fromWatch: Bool = true) -> DailyInputs {
        storedDay(today, sleep: night(start: TestCalendar.date(2026, 11, 27, 23, 45), asleepHours: hours, awakeMinutes: awakeMinutes, fromWatch: fromWatch))
    }

    func testAllThreeParts() throws {
        let history = ScoreHistory(prior(7, napSeconds: 2_700) + [tonight()], calendar: calendar)
        let sleep = try XCTUnwrap(SleepScore.compute(today, history: history, profile: thirty).value)
        XCTAssertEqual(sleep.need, SleepScore.Need(target: 8 * 3_600, debt: 7 * 3_600, naps: 2_700, need: 9 * 3_600))
        XCTAssertEqual(sleep.duration, 50, accuracy: 1e-9)
        XCTAssertEqual(try XCTUnwrap(sleep.onsetOffset), 45, accuracy: 1e-9)
        XCTAssertEqual(try XCTUnwrap(sleep.consistency), 30 * 105 / 135, accuracy: 1e-9)
        XCTAssertEqual(sleep.interruptions, 10, accuracy: 1e-9)
        XCTAssertEqual(sleep.score, 83.333, accuracy: 1e-3)
    }

    func testNeedMatchesTheScore() throws {
        let history = ScoreHistory(prior(7, napSeconds: 2_700) + [tonight()], calendar: calendar)
        let sleep = try XCTUnwrap(SleepScore.compute(today, history: history, profile: thirty).value)
        XCTAssertEqual(SleepScore.need(today, history: history, profile: thirty, target: SleepScore.defaultTarget), sleep.need)
    }

    func testNeedIsClampedByAge() throws {
        let short = prior(7, hours: 4) + [tonight(hours: 5)]
        let young = Profile(birthday: Day(year: 2004, month: 1, day: 1))
        let youngNeed = try XCTUnwrap(SleepScore.compute(today, history: ScoreHistory(short, calendar: calendar), profile: young).value).need.need
        let adultNeed = try XCTUnwrap(SleepScore.compute(today, history: ScoreHistory(short, calendar: calendar), profile: thirty).value).need.need
        XCTAssertEqual(youngNeed, 11 * 3_600)
        XCTAssertEqual(adultNeed, 10 * 3_600)
        XCTAssertEqual(SleepScore.needRange(age: 70), 5...9)
        XCTAssertEqual(SleepScore.needRange(age: nil), 6...10)
    }

    func testWithoutConsistencyScoresOutOfSeventy() throws {
        let history = ScoreHistory(prior(3) + [tonight()], calendar: calendar)
        let sleep = try XCTUnwrap(SleepScore.compute(today, history: history, profile: thirty).value)
        XCTAssertNil(sleep.consistency)
        XCTAssertEqual(sleep.consistencyNightCount, 3)
        XCTAssertEqual(sleep.score, (sleep.duration + sleep.interruptions) / 70 * 100, accuracy: 1e-9)
    }

    func testNeedsAWatchNight() {
        XCTAssertEqual(
            SleepScore.compute(today, history: ScoreHistory([tonight(fromWatch: false)], calendar: calendar), profile: thirty),
            .waiting(.missing("a night with your Watch on"))
        )
    }

    func testOnsetMinutesStartAtNoon() {
        XCTAssertEqual(SleepScore.onsetMinutes(TestCalendar.date(2026, 11, 27, 12), calendar: calendar), 0)
        XCTAssertEqual(SleepScore.onsetMinutes(TestCalendar.date(2026, 11, 27, 23), calendar: calendar), 660)
        XCTAssertEqual(SleepScore.onsetMinutes(TestCalendar.date(2026, 11, 28, 1, 30), calendar: calendar), 810)
    }

    func testPoints() {
        XCTAssertEqual(SleepScore.points(20, 5, full: 10, zero: 70), 20)
        XCTAssertEqual(SleepScore.points(20, 40, full: 10, zero: 70), 10)
        XCTAssertEqual(SleepScore.points(20, 90, full: 10, zero: 70), 0)
    }

    func testTheSleepPageSaysWhyTheNeedIsOverTheTarget() {
        let catchUp = SleepScore.Need(target: 8 * 3_600, debt: 4.8 * 3_600, naps: 0, need: 9.2 * 3_600)
        XCTAssertEqual(SleepModel.needWhy(catchUp), " · 8h target + 1h 12m owed")
        let napped = SleepScore.Need(target: 8 * 3_600, debt: 0, naps: 1_800, need: 7.5 * 3_600)
        XCTAssertEqual(SleepModel.needWhy(napped), " · 8h target − 30m napped")
        XCTAssertEqual(SleepModel.needWhy(SleepScore.Need(target: 8 * 3_600, debt: 0, naps: 0, need: 8 * 3_600)), "")
    }

    func testSleepDebtIsUnknownWithoutNights() {
        XCTAssertEqual(SleepModel.debtWords(0, nights: 0), "No nights recorded, so none is added")
        XCTAssertEqual(SleepModel.debtWords(0, nights: 7), "You're caught up")
        XCTAssertEqual(SleepModel.debtWords(2 * 3_600, nights: 5), "You're 2h 00m short; tonight makes up a quarter")
    }

    func testTonightsBedtimeIsTheNeedBeforeYourUsualWake() throws {
        let history = ScoreHistory(prior(7), calendar: calendar)
        let plan = try XCTUnwrap(BedtimePlan.tonight(today, history: history, profile: thirty, target: 8 * 3_600))
        // Six 7-hour nights before tomorrow: 6h short, a quarter owed, so 9h 30m before a 06:00 wake.
        XCTAssertEqual(plan.need.need, 9.5 * 3_600)
        XCTAssertEqual(plan.wake, TestCalendar.date(2026, 11, 29, 6))
        XCTAssertEqual(plan.inBed, TestCalendar.date(2026, 11, 28, 20, 30))
        XCTAssertEqual(plan.reminder, TestCalendar.date(2026, 11, 28, 20))
        XCTAssertTrue(plan.isShown(at: TestCalendar.date(2026, 11, 28, 19), calendar: calendar))
        XCTAssertFalse(plan.isShown(at: TestCalendar.date(2026, 11, 28, 17), calendar: calendar), "before the evening")
        XCTAssertFalse(plan.isShown(at: TestCalendar.date(2026, 11, 28, 21), calendar: calendar), "after the bedtime")
        XCTAssertEqual(TodayModel.bedtimeWords(plan, calendar: calendar), "For 9h 30m asleep before your usual 06:00 wake: 8h target, 1h 30m owed.")
        XCTAssertNil(BedtimePlan.tonight(today, history: ScoreHistory(prior(4), calendar: calendar), profile: thirty, target: 8 * 3_600))
    }

    func testTheNightsHeartRateFindsItsLow() throws {
        let start = TestCalendar.date(2026, 11, 27, 23)
        let window = DateInterval(start: start, duration: 8 * 3_600)
        let samples = (0..<96).map { index in
            HeartRateSample(time: start.addingTimeInterval(Double(index) * 300 + 60), bpm: index == 58 ? 45 : 60)
        }
        let heart = try XCTUnwrap(NightHeart.make(samples + [HeartRateSample(time: start.addingTimeInterval(-600), bpm: 30)], window: window))
        XCTAssertEqual(heart.points.count, 96, "the sample before sleep is left out")
        XCTAssertEqual(heart.lowest.bpm, 45)
        XCTAssertEqual(heart.lowest.time, start.addingTimeInterval(58.5 * 300))
        XCTAssertNil(NightHeart.make(Array(samples.prefix(5)), window: window))
    }

    func testTheOwedNightsAreTheOnesTheDebtCounts() {
        let history = ScoreHistory(prior(7) + [tonight()], calendar: calendar)
        let tomorrow = today.adding(days: 1, calendar: calendar)
        let nights = SleepModel.owedNights(before: tomorrow, history: history, target: 8 * 3_600)
        XCTAssertEqual(nights.map(\.day), (0..<7).reversed().map { today.adding(days: -$0, calendar: calendar) }, "oldest first, ending last night")
        XCTAssertEqual(nights.last?.difference ?? 0, 3_600, accuracy: 1e-6, "a long night rises above the line")
        let debt = SleepScore.need(tomorrow, history: history, profile: thirty, target: 8 * 3_600).debt
        XCTAssertEqual(nights.reduce(0.0) { $0 + max(0, -$1.difference) }, debt, accuracy: 1e-6, "short nights add up to the debt")
        XCTAssertEqual(SleepModel.owedHeadline(nights), "6 of 7 nights short")
        XCTAssertEqual(SleepModel.owedHeadline([]), "No short nights")
    }
}

/// The Sleep Regularity Index from the stored nights.
final class SleepRegularityTests: XCTestCase {
    private let calendar = TestCalendar.utc
    private let today = Day(year: 2026, month: 12, day: 6)

    /// `count` nights ending today; `start(back)` is the hour after midnight sleep begins (negative: before).
    private func history(_ count: Int, hours: Double = 8, start: (Int) -> Double) -> ScoreHistory {
        let days = (0..<count).map { back -> DailyInputs in
            let day = today.adding(days: -back, calendar: calendar)
            let begin = day.start(calendar: calendar).addingTimeInterval(start(back) * 3_600)
            return storedDay(day, sleep: night(start: begin, asleepHours: hours))
        }
        return ScoreHistory(days, calendar: calendar)
    }

    func testTheSameHoursEveryNightScoreAHundred() throws {
        let value = try XCTUnwrap(SleepRegularity.index(today, history: history(14) { _ in -1 }))
        XCTAssertEqual(value, 100, accuracy: 0.001)
    }

    func testNightsFourHoursApartScoreAThird() throws {
        // 23:00–07:00, then 03:00–11:00: each pair differs for 4 h at each end, 480 of 1,440 minutes.
        let value = try XCTUnwrap(SleepRegularity.index(today, history: history(14) { $0.isMultiple(of: 2) ? -1 : 3 }))
        XCTAssertEqual(value, 200.0 * 960 / 1_440 - 100, accuracy: 0.001)
    }

    func testWaitsForSevenPairs() {
        XCTAssertNil(SleepRegularity.index(today, history: history(7) { _ in -1 }))
        XCTAssertNotNil(SleepRegularity.index(today, history: history(8) { _ in -1 }))
    }

    func testAwakeStagesCountAsAwake() {
        let start = today.start(calendar: calendar)
        var awake = night(start: start, asleepHours: 2, awakeMinutes: 60)
        awake.phases = [
            .init(start: start, end: start.addingTimeInterval(3_600), stage: .core),
            .init(start: start.addingTimeInterval(3_600), end: start.addingTimeInterval(7_200), stage: .awake),
            .init(start: start.addingTimeInterval(7_200), end: start.addingTimeInterval(10_800), stage: .deep),
        ]
        let minutes = SleepRegularity.minutes(awake, from: start.addingTimeInterval(-12 * 3_600))
        XCTAssertEqual(minutes.filter { $0 }.count, 120)
        XCTAssertTrue(minutes[12 * 60])
        XCTAssertFalse(minutes[13 * 60 + 30])
    }

    func testWeekendShiftComparesTheMiddleOfWeekendAndWeekNights() throws {
        // Today, Dec 6, is a Sunday: weekend nights (ending Saturday or Sunday) start 2 h later.
        let shifted = history(28) { back in
            let weekday = self.calendar.component(.weekday, from: self.today.adding(days: -back, calendar: self.calendar).start(calendar: self.calendar))
            return weekday == 1 || weekday == 7 ? 1 : -1
        }
        XCTAssertEqual(try XCTUnwrap(WeekendShift.minutes(today, history: shifted)), 120, accuracy: 0.001)
        XCTAssertEqual(try XCTUnwrap(WeekendShift.minutes(today, history: history(28) { _ in -1 })), 0, accuracy: 0.001)
        XCTAssertNil(WeekendShift.minutes(today, history: history(8) { _ in -1 }), "only 3 weekend nights")
        XCTAssertEqual(SleepModel.weekendWords(5), "Weekends: the middle of your sleep within 15 min of weeknights, over 4 weeks.")
        XCTAssertEqual(SleepModel.weekendWords(-40), "Weekends: the middle of your sleep 40m earlier than weeknights, over 4 weeks.")
        XCTAssertEqual(SleepModel.weekendWords(72), "Weekends: the middle of your sleep 1h 12m later than weeknights, over 4 weeks."
                       + " An hour or more went with a slightly larger waist in a review of 27 studies, which observed rather than tested.")
    }

    func testTheSleepPageShowsTheIndexAndYesterdaysDaylight() {
        var days = (0..<20).map { back -> DailyInputs in
            let day = today.adding(days: -back, calendar: calendar)
            return storedDay(day, sleep: night(start: day.start(calendar: calendar).addingTimeInterval(-3_600), asleepHours: 8),
                             daylight: Double(30 + back))
        }
        days[0] = storedDay(today, sleep: days[0].sleep, daylight: 5)
        let model = SleepModel.make(history: days, profile: Profile(), day: today, target: 8 * 3_600, calendar: calendar)
        XCTAssertEqual(model.regularity ?? 0, 100, accuracy: 0.001)
        XCTAssertEqual(model.daylight, 31, "the day before the night, not the morning after")
        XCTAssertNotNil(model.daylightUsual)
        XCTAssertEqual(model.bedtimes.last?.wake ?? 0, (model.bedtimes.last?.onset ?? 0) + 480, accuracy: 0.01)
    }

    func testBreathingDisturbancesSitAgainstYourUsualNights() throws {
        let days = (0..<40).map { back -> DailyInputs in
            let day = today.adding(days: -back, calendar: calendar)
            return storedDay(day, sleep: night(start: day.start(calendar: calendar).addingTimeInterval(-3_600), asleepHours: 8),
                             breathing: back == 0 ? 9.5 : 3 + Double(back % 5) * 0.5)
        }
        let model = SleepModel.make(history: days, profile: Profile(), day: today, target: 8 * 3_600, calendar: calendar)
        XCTAssertEqual(model.breathing, 9.5)
        let usual = try XCTUnwrap(model.breathingUsual)
        XCTAssertEqual(usual.place(9.5), .above)
        XCTAssertEqual(model.breathingNights.count, SleepModel.breathingSparkNights)
        XCTAssertEqual(model.breathingNights.last, 9.5, "tonight last")

        let early = SleepModel.make(history: Array(days.prefix(10)), profile: Profile(), day: today, target: 8 * 3_600, calendar: calendar)
        XCTAssertNil(early.breathingUsual, "fewer than 14 nights before")
    }

}
