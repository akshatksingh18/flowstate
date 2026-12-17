import XCTest
@testable import FlowState

final class WeekReviewTests: XCTestCase {
    private let calendar = TestCalendar.utc
    private let locale = Locale(identifier: "en_US")
    /// A Wednesday; with Monday weeks the last finished week is Nov 23 to Nov 29.
    private let today = Day(year: 2026, month: 12, day: 2)

    private func day(_ month: Int, _ day: Int) -> Day { Day(year: 2026, month: month, day: day) }

    private func values(_ days: ClosedRange<Int>, _ value: Double, month: Int = 11) -> [DayValue] {
        days.map { DayValue(day: day(month, $0), value: value) }
    }

    func testTheReviewSetsLastWeekBesideTheOneBefore() throws {
        let trends = TrendsModel(today: today, units: [.weight: "kg"], series: [
            .recovery: values(16...22, 50) + values(23...29, 60),
            .calories: values(23...27, 2_000),
            .protein: values(23...27, 150),
            .weight: [DayValue(day: day(11, 22), value: 80), DayValue(day: day(11, 29), value: 79.6)],
        ])
        let review = try XCTUnwrap(WeekReview.make(trends: trends, history: [], finished: [], splits: [], rest: [day(11, 28)],
                                                   today: today, weekday: 2, calendar: calendar, locale: locale))
        XCTAssertEqual(review.title, "Nov 23 to Nov 29")
        XCTAssertEqual(review.rows.map(\.label), ["Recovery", "Food logged", "Weight", "Rest days"])
        XCTAssertEqual(review.rows[0].value, "60")
        XCTAssertEqual(review.rows[0].sub, "a day on average · 50 the week before")
        XCTAssertEqual(review.rows[1].value, "5 of 7 days")
        XCTAssertEqual(review.rows[1].sub, "about 2,000 kcal a day and 150 g protein")
        XCTAssertEqual(review.rows[2].value, "79.6 kg")
        XCTAssertEqual(review.rows[2].sub, "7-day average · down 0.4 from the week before")
        XCTAssertEqual(review.rows[3].value, "1")
        XCTAssertNil(review.next)

        XCTAssertNil(WeekReview.make(trends: TrendsModel(today: today, units: [:], series: [:]), history: [], finished: [], splits: [],
                                     rest: [], today: today, weekday: 2, calendar: calendar, locale: locale))
    }

    func testTodayOffersTheReviewOnTheWeeksFirstTwoDays() {
        XCTAssertTrue(WeekReview.isOnToday(day(11, 30), weekday: 2, calendar: calendar))
        XCTAssertTrue(WeekReview.isOnToday(day(12, 1), weekday: 2, calendar: calendar))
        XCTAssertFalse(WeekReview.isOnToday(day(12, 2), weekday: 2, calendar: calendar))
    }

    func testRestDaysBridgeARunWithoutCounting() {
        let today = day(11, 29)
        let logged: Set<Day> = [day(11, 22), day(11, 25), day(11, 27)]
        let run = StreaksModel.run(logged, today: today, rest: [day(11, 23), day(11, 24), day(11, 26), day(11, 28)], calendar: calendar)
        XCTAssertEqual(run.current, 3)
        XCTAssertEqual(run.best, 3)
        // Without Rest mode, 4 missed days in 7 break it: only 2 of them can be rest days.
        let without = StreaksModel.run(logged, today: today, calendar: calendar)
        XCTAssertEqual(without.current, 2)
        XCTAssertEqual(without.best, 2)
    }

    func testRestModeKeepsItsDaysOnceTurnedOff() {
        var preferences = Preferences()
        XCTAssertFalse(preferences.isResting)
        preferences.setResting(true, today: day(11, 26), calendar: calendar)
        preferences.setResting(true, today: day(11, 27), calendar: calendar)
        XCTAssertTrue(preferences.isResting)
        XCTAssertEqual(preferences.rest(through: day(11, 28), calendar: calendar), [day(11, 26), day(11, 27), day(11, 28)])
        preferences.setResting(false, today: day(11, 28), calendar: calendar)
        XCTAssertFalse(preferences.isResting)
        XCTAssertEqual(preferences.rest(through: day(12, 5), calendar: calendar), [day(11, 26), day(11, 27), day(11, 28)])
    }
}
