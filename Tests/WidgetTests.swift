import XCTest
@testable import FlowState

final class WidgetTests: XCTestCase {
    func testTheSharedGroupIsTheRequestedOneOrItsShortestRenaming() throws {
        XCTAssertEqual(SharedGroup.choose(from: ["group.com.akshat.personal.flowstate"]), SharedGroup.requested)
        XCTAssertEqual(SharedGroup.choose(from: ["group.com.akshat.personal.flowstate.ABC123.default",
                                                 "group.com.akshat.personal.flowstate.ABC123",
                                                 "group.other"]), "group.com.akshat.personal.flowstate.ABC123")
        XCTAssertNil(SharedGroup.choose(from: ["group.com.akshat.personal.flowstatex"]))
        let plist = """
        junk<?xml version="1.0" encoding="UTF-8"?><plist version="1.0"><dict><key>Entitlements</key><dict>
        <key>com.apple.security.application-groups</key><array><string>group.com.akshat.personal.flowstate.T1</string></array>
        </dict></dict></plist>junk
        """
        XCTAssertEqual(SharedGroup.grantedGroups(profile: Data(plist.utf8)), ["group.com.akshat.personal.flowstate.T1"])
        XCTAssertNil(SharedGroup.grantedGroups(profile: Data("no plist".utf8)))
        XCTAssertNil(SharedGroup.file(bundle: Bundle(for: WidgetTests.self)), "no profile, no container")
    }

    func testTheWidgetsWordsAndTheSnapshotsDay() throws {
        let calendar = TestCalendar.utc
        let now = TestCalendar.date(2026, 12, 12, 9)
        var snapshot = WidgetSnapshot.placeholder(now: now, calendar: calendar)
        XCTAssertEqual(TodayWidgetText.scores(snapshot), "R 64 · S 9.8 · Sl 82")
        XCTAssertEqual(TodayWidgetText.inline(snapshot), "Recovery 64 · 640 kcal left")
        XCTAssertEqual(TodayWidgetText.shortPlan("Lift day: Push A · 1 of 3 done this week"), "Lift day: Push A")
        XCTAssertEqual(TodayWidgetText.shortPlan("Lift day: Push A"), "Lift day: Push A")
        XCTAssertTrue(snapshot.isCurrent(at: TestCalendar.date(2026, 12, 12, 23), calendar: calendar))
        XCTAssertFalse(snapshot.isCurrent(at: TestCalendar.date(2026, 12, 13, 0, 1), calendar: calendar))
        snapshot = WidgetSnapshot(day: snapshot.day, written: now,
                                  scores: [WidgetSnapshot.Score(name: "Recovery", text: "3/4", fraction: 0.75, isReady: false)])
        XCTAssertEqual(TodayWidgetText.inline(snapshot), "Recovery —")
        let decoded = try JSONDecoder().decode(WidgetSnapshot.self, from: JSONEncoder().encode(snapshot))
        XCTAssertEqual(decoded, snapshot)
    }

    @MainActor
    func testTheRestTimersButtonsReachTheApp() async throws {
        let before = RestControl.run
        defer { RestControl.run = before }
        var taps: [RestControl.Action] = []
        RestControl.run = { taps.append($0) }
        _ = try await MoreRestIntent().perform()
        _ = try await SkipRestIntent().perform()
        XCTAssertEqual(taps, [.more, .skip])
    }
}
