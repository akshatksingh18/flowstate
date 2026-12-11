import XCTest
@testable import FlowState

/// Today's note after an update: when it shows, a first install, dismissing it and the entries.
final class WhatsNewTests: XCTestCase {
    private let sample = [
        WhatsNew.Entry(build: 30, lines: ["thirty"]),
        WhatsNew.Entry(build: 20, lines: ["twenty a", "twenty b"]),
        WhatsNew.Entry(build: 10, lines: ["ten"]),
    ]

    private func temporaryDefaults() throws -> UserDefaults {
        let name = "whats-new-\(UUID().uuidString)"
        addTeardownBlock { UserDefaults().removePersistentDomain(forName: name) }
        return try XCTUnwrap(UserDefaults(suiteName: name))
    }

    func testItShowsEveryEntryAfterTheBuildLastSeenUpToThisOne() {
        XCTAssertEqual(WhatsNew.lines(current: 30, seen: 10, entries: sample), ["thirty", "twenty a", "twenty b"], "newest first")
        XCTAssertEqual(WhatsNew.lines(current: 25, seen: 10, entries: sample), ["twenty a", "twenty b"], "not a later build's")
        XCTAssertEqual(WhatsNew.lines(current: 30, seen: 0, entries: sample).count, 4)
        XCTAssertEqual(WhatsNew.lines(current: 30, seen: 30, entries: sample), [], "already seen")
        XCTAssertEqual(WhatsNew.lines(current: 25, seen: 22, entries: sample), [], "a build with no news")
        XCTAssertEqual(WhatsNew.lines(current: 20, seen: 30, entries: sample), [], "an older build installed again")
    }

    func testAFirstInstallShowsNothingAndAnUpdateFromBeforeTheNoteShowsEverything() throws {
        XCTAssertEqual(WhatsNew.seenAtLaunch(stored: nil, current: 59, hasSynced: false), 59)
        XCTAssertEqual(WhatsNew.seenAtLaunch(stored: nil, current: 59, hasSynced: true), 0)
        XCTAssertEqual(WhatsNew.seenAtLaunch(stored: 57, current: 59, hasSynced: true), 57)

        let fresh = try temporaryDefaults()
        XCTAssertEqual(WhatsNew.pending(current: 59, defaults: fresh), [], "nothing before the launch is recorded")
        WhatsNew.recordLaunch(current: 59, hasSynced: false, defaults: fresh)
        XCTAssertEqual(WhatsNew.pending(current: 59, defaults: fresh), [])

        let newest = try XCTUnwrap(WhatsNew.entries.first?.build)
        let updated = try temporaryDefaults()
        WhatsNew.recordLaunch(current: newest, hasSynced: true, defaults: updated)
        XCTAssertEqual(WhatsNew.pending(current: newest, defaults: updated), WhatsNew.entries.flatMap(\.lines))
        WhatsNew.recordLaunch(current: newest, hasSynced: false, defaults: updated)
        XCTAssertFalse(WhatsNew.pending(current: newest, defaults: updated).isEmpty, "a later launch changes nothing")
    }

    func testDismissingStoresThisBuildUntilTheNextWithNews() throws {
        let newest = try XCTUnwrap(WhatsNew.entries.first?.build)
        let defaults = try temporaryDefaults()
        WhatsNew.recordLaunch(current: newest - 1, hasSynced: true, defaults: defaults)
        WhatsNew.dismiss(current: newest - 1, defaults: defaults)
        XCTAssertEqual(defaults.object(forKey: WhatsNew.seenKey) as? Int, newest - 1)
        XCTAssertEqual(WhatsNew.pending(current: newest - 1, defaults: defaults), [])
        XCTAssertEqual(WhatsNew.pending(current: newest, defaults: defaults), WhatsNew.entries.first?.lines)
        WhatsNew.dismiss(current: nil, defaults: defaults)
        XCTAssertEqual(defaults.object(forKey: WhatsNew.seenKey) as? Int, newest - 1, "no build number, nothing stored")
    }

    func testTheEntriesAreNewestFirstWithWordsThatRead() {
        let builds = WhatsNew.entries.map(\.build)
        XCTAssertEqual(builds, builds.sorted(by: >))
        XCTAssertEqual(Set(builds).count, builds.count, "one entry per build")
        let all = WhatsNew.entries.flatMap(\.lines)
        XCTAssertLessThanOrEqual(all.count, 8, "the jump from build 16 stays short")
        for line in all {
            XCTAssertFalse(line.isEmpty)
            XCTAssertFalse(String(WhatsNewWords.styled(line).characters).contains("**"), line)
        }
        XCTAssertEqual(WhatsNewWords.rowSub(count: 1, version: "0.40.0"), "1 change in version 0.40.0")
        XCTAssertEqual(WhatsNewWords.rowSub(count: 8, version: "0.40.0"), "8 changes in version 0.40.0")
    }

    func testSyncStateKnowsWhetherASyncHasStarted() throws {
        let state = SyncState(defaults: try temporaryDefaults())
        XCTAssertFalse(state.hasStarted)
        _ = state.epoch(now: TestCalendar.date(2026, 12, 9), calendar: TestCalendar.utc)
        XCTAssertTrue(state.hasStarted)
    }
}
