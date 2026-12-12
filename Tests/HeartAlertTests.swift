import HealthKit
import XCTest
@testable import FlowState

/// Apple Watch's heart alerts: which day each belongs to and what Recovery says about them.
final class HeartAlertTests: XCTestCase {
    private let calendar = TestCalendar.utc
    private let saturday = Day(year: 2026, month: 11, day: 28)

    private func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date { TestCalendar.date(2026, 11, day, hour, minute) }

    /// Friday 23:00 to Saturday 07:00, then Saturday 23:00 into Sunday.
    private var raw: RawDay {
        var raw = RawDay(day: saturday)
        raw.sleep = [
            SleepSegment(start: at(27, 23), end: at(28, 7), stage: .core, fromWatch: true),
            SleepSegment(start: at(28, 23), end: at(29, 0, 30), stage: .core, fromWatch: true),
        ]
        return raw
    }

    func testAnAlertAsleepBelongsToTheMorningThatSleepEnded() {
        var raw = raw
        let inNight = HeartAlert(kind: .low, time: at(27, 23, 40), threshold: 40)
        let afternoon = HeartAlert(kind: .high, time: at(28, 14, 5), threshold: 120)
        let fridayEvening = HeartAlert(kind: .high, time: at(27, 21), threshold: 120)
        let nextNight = HeartAlert(kind: .irregular, time: at(28, 23, 30), threshold: nil)
        raw.heartAlerts = [afternoon, nextNight, fridayEvening, inNight]
        XCTAssertEqual(DailyInputs(raw, calendar: calendar).heartAlerts, [inNight, afternoon],
                       "Friday 23:40 asleep is Saturday's; Friday 21:00 awake is Friday's; Saturday 23:30 asleep is Sunday's")
    }

    func testReadAndNoneIsEmptyAndAnOlderDayIsNil() throws {
        XCTAssertEqual(DailyInputs(raw, calendar: calendar).heartAlerts, [], "read, none sent")
        XCTAssertNil(storedDay(saturday).heartAlerts, "stored before they were read")
        var withAlert = raw
        withAlert.heartAlerts = [HeartAlert(kind: .high, time: at(28, 14, 5), threshold: 120)]
        let inputs = DailyInputs(withAlert, calendar: calendar)
        XCTAssertEqual(try JSONDecoder().decode(DailyInputs.self, from: JSONEncoder().encode(inputs)), inputs)
    }

    func testAlertsNeverChangeRecovery() {
        var quiet = raw
        quiet.heartRate = [TimedValue(start: at(28, 3), end: at(28, 3), value: 52)]
        var alerted = quiet
        alerted.heartAlerts = [HeartAlert(kind: .low, time: at(28, 3, 40), threshold: 40),
                               HeartAlert(kind: .irregular, time: at(28, 4, 12), threshold: nil)]
        var stripped = DailyInputs(alerted, calendar: calendar)
        XCTAssertEqual(stripped.heartAlerts?.count, 2)
        stripped.heartAlerts = []
        XCTAssertEqual(stripped, DailyInputs(quiet, calendar: calendar), "the alerts change nothing else in the day's inputs")
    }

    func testOneAlertSaysWhatTheWatchSentWithItsSetting() throws {
        let high = try XCTUnwrap(HeartAlertWords.line([HeartAlert(kind: .high, time: at(28, 14, 5), threshold: 120)],
                                                      day: saturday, calendar: calendar))
        XCTAssertEqual(high, .init(title: "Apple Watch sent a high heart rate alert at 14:05", sub: "Above 120 bpm, your setting"))
        let irregular = try XCTUnwrap(HeartAlertWords.line([HeartAlert(kind: .irregular, time: at(28, 4, 12), threshold: nil)],
                                                           day: saturday, calendar: calendar))
        XCTAssertEqual(irregular, .init(title: "Apple Watch sent an irregular rhythm alert at 04:12", sub: nil))
    }

    func testSeveralAlertsAreListedAndAnEmptyDayHasNoLine() throws {
        let alerts = [HeartAlert(kind: .low, time: at(27, 23, 40), threshold: 40),
                      HeartAlert(kind: .irregular, time: at(28, 4, 12), threshold: nil)]
        let line = try XCTUnwrap(HeartAlertWords.line(alerts, day: saturday, calendar: calendar))
        XCTAssertEqual(line, .init(title: "Apple Watch sent 2 heart alerts",
                                   sub: "Low heart rate 23:40 the evening before · irregular rhythm 04:12"))
        XCTAssertEqual(HeartAlertWords.pageLine(alerts, day: saturday, calendar: calendar),
                       "Apple Watch: low heart rate alert 23:40 the evening before, irregular rhythm alert 04:12")
        XCTAssertEqual(HeartAlertWords.rows(alerts, day: saturday, calendar: calendar), [
            .init(label: "Low heart rate", sub: "23:40 the evening before · below 40 bpm, your setting"),
            .init(label: "Irregular rhythm", sub: "04:12"),
        ])
        XCTAssertNil(HeartAlertWords.line([], day: saturday, calendar: calendar))
        XCTAssertNil(HeartAlertWords.line(nil, day: saturday, calendar: calendar))
        XCTAssertNil(HeartAlertWords.pageLine([], day: saturday, calendar: calendar))
    }

    func testEachKindIsReadAndObserved() {
        XCTAssertEqual(HealthCatalog.heartAlerts.map { $0.1 }, HeartAlert.Kind.allCases)
        for (identifier, _) in HealthCatalog.heartAlerts {
            let type = HKCategoryType(identifier)
            XCTAssertTrue(HealthCatalog.readTypes.contains(type), identifier.rawValue)
            XCTAssertTrue(HealthCatalog.observed.contains { $0.type == type }, identifier.rawValue)
        }
    }

    func testTheWordsStayFactual() {
        let all = HeartAlertWords.about.map(\.text).joined(separator: " ")
            + HeartAlert.Kind.allCases.map(HeartAlertWords.name).joined(separator: " ")
        for word in ["AFib", "fibrillation", "doctor", "danger", "risk", "normal", "healthy", "worry"] {
            XCTAssertFalse(all.localizedCaseInsensitiveContains(word), word)
        }
        XCTAssertTrue(all.contains("no score uses them"))
        XCTAssertTrue(HeartAlertWords.about.contains { $0.text.contains("Health app") })
    }
}
