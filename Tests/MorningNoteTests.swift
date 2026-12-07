import XCTest
@testable import FlowState

/// The morning note: silent on ordinary nights, a word when vitals or sleep are off.
final class MorningNoteTests: XCTestCase {
    private let calendar = TestCalendar.utc
    private let today = Day(year: 2026, month: 12, day: 6)
    private let thirty = Profile(birthday: Day(year: 1996, month: 6, day: 1), sex: .male)

    /// 20 steady 8-hour nights, then last night's sleep and vitals.
    private func history(asleep: Double, heart: Double = 51, temperature: Double = 35.45, fromWatch: Bool = true) -> ScoreHistory {
        func sleep(_ day: Day, hours: Double, watch: Bool = true) -> SleepNight {
            night(start: day.start(calendar: calendar).addingTimeInterval(-3_600), asleepHours: hours, fromWatch: watch)
        }
        var days = (1...20).map { back -> DailyInputs in
            let day = today.adding(days: -back, calendar: calendar)
            return storedDay(day, sleep: sleep(day, hours: 8), sleepingHeartRate: back.isMultiple(of: 2) ? 50 : 52,
                             respiratoryRate: back.isMultiple(of: 2) ? 14.4 : 14.8, wristTemperature: back.isMultiple(of: 2) ? 35.4 : 35.5)
        }
        days.append(storedDay(today, sleep: sleep(today, hours: asleep, watch: fromWatch), sleepingHeartRate: heart,
                              respiratoryRate: 14.6, wristTemperature: temperature))
        return ScoreHistory(days, calendar: calendar)
    }

    func testSilentOnAnOrdinaryNight() {
        XCTAssertNil(MorningNote.make(today, history: history(asleep: 7.5), profile: thirty, target: 8 * 3_600))
    }

    func testAShortNightSpeaks() {
        let note = MorningNote.make(today, history: history(asleep: 6), profile: thirty, target: 8 * 3_600)
        XCTAssertEqual(note, MorningNote(title: "A short night", body: "You slept 6h of the 8h you needed."))
    }

    func testVitalsOutsideTheirRangeSpeak() {
        let note = MorningNote.make(today, history: history(asleep: 8, heart: 58, temperature: 36.05), profile: thirty, target: 8 * 3_600)
        XCTAssertEqual(note?.title, "2 vitals outside your range")
        XCTAssertEqual(note?.body, TodayModel.vitalsWords(TodayModel.vitalsNote(today, history: history(asleep: 8, heart: 58, temperature: 36.05))))
        let both = MorningNote.make(today, history: history(asleep: 6, heart: 58, temperature: 36.05), profile: thirty, target: 8 * 3_600)
        XCTAssertEqual(both?.title, "A short night, and vitals off")
        XCTAssertEqual(both?.body.hasPrefix("You slept 6h of the 8h you needed. Sleeping heart rate"), true)
    }

    func testNeedsAWatchNight() {
        XCTAssertNil(MorningNote.make(today, history: history(asleep: 5, fromWatch: false), profile: thirty, target: 8 * 3_600))
    }

    func testOnceAMorningBeforeNoon() {
        let morning = TestCalendar.date(2026, 12, 6, 7, 10)
        XCTAssertTrue(MorningNote.isDue(today, now: morning, lastSent: today.adding(days: -1, calendar: calendar), calendar: calendar))
        XCTAssertFalse(MorningNote.isDue(today, now: morning, lastSent: today, calendar: calendar), "already sent today")
        XCTAssertFalse(MorningNote.isDue(today, now: TestCalendar.date(2026, 12, 6, 12, 0), lastSent: nil, calendar: calendar), "noon is too late")
    }
}
