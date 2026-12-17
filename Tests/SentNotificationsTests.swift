import XCTest
@testable import FlowState

final class SentNotificationsTests: XCTestCase {
    private let now = TestCalendar.date(2026, 12, 16, 12)

    private func item(_ id: String, hours: Double, title: String = "T") -> SentNotification {
        SentNotification(id: id, title: title, body: "", date: now.addingTimeInterval(hours * 3_600))
    }

    func testSettingAgainReplacesWhatIsStillToCome() {
        let sent = item("flowstate.bedtime", hours: -20, title: "Yesterday's")
        let pending = item("flowstate.bedtime", hours: 10, title: "Tonight's")
        var list = SentNotifications.recording(sent, in: [], now: now)
        list = SentNotifications.recording(pending, in: list, now: now)
        list = SentNotifications.recording(item("flowstate.bedtime", hours: 11, title: "Moved"), in: list, now: now)
        XCTAssertEqual(list.map(\.title), ["Yesterday's", "Moved"], "the one already sent stays")
    }

    func testCancellingDropsOnlyWhatIsStillToCome() {
        let list = [item("flowstate.log.meal.dinner.1", hours: -2), item("flowstate.log.meal.dinner.2", hours: 5)]
        let left = SentNotifications.cancelling(["flowstate.log.meal.dinner.1", "flowstate.log.meal.dinner.2"], in: list, now: now)
        XCTAssertEqual(left.map(\.id), ["flowstate.log.meal.dinner.1"])
    }

    func testSentIsTheLast90DaysNewestFirst() {
        let list = [item("a", hours: -1), item("b", hours: -91 * 24), item("c", hours: 3), item("d", hours: -5)]
        XCTAssertEqual(SentNotifications.sent(list, now: now).map(\.id), ["a", "d"])
        XCTAssertEqual(SentNotifications.pruned(list, now: now).map(\.id), ["a", "c", "d"])
    }

    func testUnreadUntilThePageIsOpened() {
        let sent = SentNotifications.sent([item("a", hours: -1)], now: now)
        XCTAssertTrue(SentNotifications.unread(sent, seen: nil))
        XCTAssertTrue(SentNotifications.unread(sent, seen: now.addingTimeInterval(-7_200)))
        XCTAssertFalse(SentNotifications.unread(sent, seen: now))
        XCTAssertFalse(SentNotifications.unread([], seen: nil))
    }

    func testTheFileKeepsWhatIsRecorded() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let log = SentNotifications(file: folder.appendingPathComponent("sent.json"))
        log.change(now: now) { SentNotifications.recording(self.item("flowstate.morning", hours: -1), in: $0, now: self.now) }
        XCTAssertEqual(log.sent(now: now).map(\.kind), [.morning])
    }

    func testKindsAndDays() {
        XCTAssertEqual(item("flowstate.reminder.backup", hours: 0).kind, .backup)
        XCTAssertEqual(item("flowstate.log.weight.123", hours: 0).kind, .weight)
        XCTAssertEqual(item("flowstate.log.failed", hours: 0).kind, .other)
        let groups = NotificationsModel.groups([item("a", hours: -1), item("b", hours: -30), item("c", hours: -2)],
                                               today: Day(now, calendar: TestCalendar.utc), calendar: TestCalendar.utc,
                                               locale: Locale(identifier: "en_US"))
        XCTAssertEqual(groups.map(\.title), ["Today", "Yesterday"])
        XCTAssertEqual(groups[0].items.map(\.id), ["a", "c"])
    }
}
