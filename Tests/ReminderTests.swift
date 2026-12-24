import XCTest
@testable import FlowState

final class ReminderTests: XCTestCase {
    private let calendar = TestCalendar.utc
    private let now = TestCalendar.date(2026, 11, 29, 10)

    private func current(_ facts: Reminder.Facts) -> Reminder? {
        Reminder.current(facts, now: now, calendar: calendar)
    }

    func testABackupIsRemindedOfAfterTwoWeeks() {
        XCTAssertNil(current(Reminder.Facts()))
        XCTAssertNil(current(Reminder.Facts(lastExport: TestCalendar.date(2026, 11, 15, 23))))
        XCTAssertEqual(current(Reminder.Facts(lastExport: TestCalendar.date(2026, 11, 14, 23))), .backup(days: 15))
        XCTAssertNil(current(Reminder.Facts(firstOpened: TestCalendar.date(2026, 11, 20))))
        XCTAssertEqual(current(Reminder.Facts(firstOpened: TestCalendar.date(2026, 11, 1))), .backup(days: nil))
    }

    func testTheInstallsEndComesFirst() {
        let old = TestCalendar.date(2026, 11, 1)
        XCTAssertEqual(current(Reminder.Facts(lastExport: old, expiry: TestCalendar.date(2026, 11, 30, 8))), .installEnds(today: false))
        XCTAssertEqual(current(Reminder.Facts(lastExport: old, expiry: TestCalendar.date(2026, 11, 29, 20))), .installEnds(today: true))
        XCTAssertEqual(current(Reminder.Facts(lastExport: old, expiry: TestCalendar.date(2026, 12, 1, 8))), .backup(days: 28))
        XCTAssertEqual(current(Reminder.Facts(lastExport: old, expiry: TestCalendar.date(2026, 11, 29, 8))), .backup(days: 28))
    }

    func testAnAutomaticBackupIsRemindedOfOnlyWhenItStops() {
        let old = TestCalendar.date(2026, 11, 1)
        XCTAssertNil(current(Reminder.Facts(lastExport: old, automatic: .working)))
        XCTAssertEqual(current(Reminder.Facts(lastExport: now, automatic: .stopped)), .backupStopped)
        XCTAssertTrue(Reminder.alerts(Reminder.Facts(lastExport: now, automatic: .working), now: now, calendar: calendar).isEmpty)
        XCTAssertEqual(Reminder.alerts(Reminder.Facts(lastExport: now, automatic: .stopped), now: now, calendar: calendar).count, 1)
        XCTAssertNil(current(Reminder.Facts(lastExport: now, automatic: .stopped, snoozedUntil: TestCalendar.date(2026, 11, 30))))
        XCTAssertEqual(Reminder.backupStopped.title, "Automatic backup stopped")
    }

    func testPuttingItOffLastsUntilTomorrow() throws {
        let tomorrow = Reminder.tomorrow(now, calendar: calendar)
        XCTAssertEqual(tomorrow, TestCalendar.date(2026, 11, 30))
        let facts = Reminder.Facts(lastExport: TestCalendar.date(2026, 11, 1), snoozedUntil: tomorrow)
        XCTAssertNil(current(facts))
        XCTAssertNotNil(Reminder.current(facts, now: tomorrow, calendar: calendar))

        let name = "reminder-tests"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        XCTAssertNil(Reminder.snoozedUntil(defaults))
        Reminder.snooze(now: now, calendar: calendar, defaults)
        XCTAssertEqual(Reminder.snoozedUntil(defaults), tomorrow)
    }

    func testNotificationsComeAtNineAndNeverInThePast() {
        let facts = Reminder.Facts(lastExport: TestCalendar.date(2026, 11, 20, 21), expiry: TestCalendar.date(2026, 12, 7, 14, 51))
        XCTAssertEqual(Reminder.alerts(facts, now: now, calendar: calendar), [
            Reminder.Alert(reminder: .backup(days: 15), date: TestCalendar.date(2026, 12, 5, 9)),
            Reminder.Alert(reminder: .installEnds(today: false), date: TestCalendar.date(2026, 12, 6, 9)),
        ])
        XCTAssertTrue(Reminder.alerts(facts, now: TestCalendar.date(2026, 12, 6, 9), calendar: calendar).isEmpty)
        XCTAssertEqual(Reminder.alerts(Reminder.Facts(firstOpened: now), now: now, calendar: calendar).map(\.reminder), [.backup(days: nil)])
    }

    func testWords() {
        XCTAssertEqual(Reminder.backup(days: 15).title, "Back up your records")
        XCTAssertEqual(Reminder.backup(days: 15).sub, "Last backup 15 days ago")
        XCTAssertEqual(Reminder.backup(days: nil).sub, "They are only on this phone, with no backup yet")
        XCTAssertEqual(Reminder.installEnds(today: false).title, "The install ends tomorrow")
        XCTAssertEqual(Reminder.installEnds(today: true).title, "The install ends today")
        XCTAssertEqual(Reminder.installEnds(today: true).sub, "Renew it with IPA Installer to keep the app opening")
    }
}
