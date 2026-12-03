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
        XCTAssertEqual(SleepModel.needWhy(catchUp), " (8h 00m target + 1h 12m to catch up)")
        let napped = SleepScore.Need(target: 8 * 3_600, debt: 0, naps: 1_800, need: 7.5 * 3_600)
        XCTAssertEqual(SleepModel.needWhy(napped), " (8h 00m target − 0h 30m napped)")
        XCTAssertEqual(SleepModel.needWhy(SleepScore.Need(target: 8 * 3_600, debt: 0, naps: 0, need: 8 * 3_600)), "")
    }
}
