import XCTest
@testable import FlowState

final class DaysTests: XCTestCase {
    private let calendar = TestCalendar.utc
    private let us = Locale(identifier: "en_US")
    private let today = Day(year: 2026, month: 11, day: 28)

    func testMonthStartsOnTheChosenWeekday() {
        // November 2026 starts on a Sunday and has 30 days.
        let sunday = MonthGrid.make(containing: today, weekday: 1, calendar: calendar, locale: us)
        XCTAssertEqual(sunday.title, "November 2026")
        XCTAssertEqual(sunday.letters, ["S", "M", "T", "W", "T", "F", "S"])
        XCTAssertEqual(sunday.weeks.first?.first, Day(year: 2026, month: 11, day: 1))
        XCTAssertEqual(sunday.weeks.count, 5)
        XCTAssertEqual(sunday.weeks.joined().compactMap { $0 }.count, 30)

        let monday = MonthGrid.make(containing: today, weekday: 2, calendar: calendar, locale: us)
        XCTAssertEqual(monday.letters.first, "M")
        XCTAssertEqual(monday.weeks.first?.last, Day(year: 2026, month: 11, day: 1))
        XCTAssertEqual(monday.weeks.count, 6)
        XCTAssertTrue(monday.weeks.allSatisfy { $0.count == 7 })
        XCTAssertEqual(monday.last, Day(year: 2026, month: 11, day: 30))
    }

    func testMonthMarksOnlyDaysWithARecovery() {
        let history = (0..<40).map { (back: Int) -> DailyInputs in
            let day = today.adding(days: -back, calendar: calendar)
            return storedDay(day, sleep: night(start: day.start(calendar: calendar), asleepHours: 7 + Double(back % 3) * 0.2),
                             rmssd: 40 + Double(back % 7), series: 10, sleepingHeartRate: 50 + Double(back % 4))
        }
        let bands = MonthGrid.make(containing: today, weekday: 2, calendar: calendar, locale: us).bands(history, calendar: calendar)
        XCTAssertNotNil(bands[today])
        XCTAssertNil(bands[today.adding(days: 1, calendar: calendar)])
        XCTAssertNil(bands[Day(year: 2026, month: 10, day: 31)])
    }

    func testDayTitleNamesNearDays() {
        func title(_ back: Int) -> String {
            Format.dayTitle(today.adding(days: -back, calendar: calendar), today: today, calendar: calendar, locale: us)
        }
        XCTAssertEqual(title(0), "Today")
        XCTAssertEqual(title(1), "Yesterday")
        XCTAssertEqual(title(3), "Wed, Nov 25")
    }

    func testBandsReadWithoutTheirColour() {
        XCTAssertEqual([Recovery.Band.green, .yellow, .red].map(ScoreSummary.bandWord), ["High", "Medium", "Low"])
        XCTAssertEqual([Recovery.Band.green, .yellow, .red].map(ScoreSummary.bandMark), ["▲ High", "● Medium", "▼ Low"])
    }

    func testScorePagesOfAPastDayReadAsPast() {
        let day = today.adding(days: -2, calendar: calendar)
        let profile = Profile(birthday: nil, sex: nil)
        XCTAssertEqual(RecoveryModel.make(history: [], day: day, isToday: false, calendar: calendar).headline, "No Recovery for this day")
        XCTAssertEqual(SleepModel.make(history: [], profile: profile, day: day, isToday: false, target: 8 * 3_600, calendar: calendar).headline,
                       "No Sleep score for this day")
        let strain = StrainModel.make(history: [], profile: profile, day: day, isToday: false, weekday: 2, calendar: calendar)
        XCTAssertEqual(strain.headline, "No Strain for this day")
        XCTAssertNil(strain.weekLoad)
        XCTAssertFalse(strain.week.contains { $0.isToday })
    }
}
