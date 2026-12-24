import XCTest
@testable import FlowState

/// Problem reports kept on the phone: the files, Today's note and the words.
final class ProblemReportTests: XCTestCase {
    private let calendar = TestCalendar.utc
    private let now = TestCalendar.date(2026, 12, 8, 7, 40)

    private func report(_ kind: ProblemReport.Kind, at date: Date, tab: String? = "Lifts") -> ProblemReport {
        ProblemReport(id: UUID(), kind: kind, at: date, build: "56", tab: kind == .crash ? tab : nil,
                      exception: kind == .crash ? 6 : nil, signal: kind == .crash ? 5 : nil, reason: nil,
                      hangSeconds: kind == .hang ? 4.2 : nil)
    }

    private func temporaryLog() throws -> ProblemLog {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("problems-\(UUID().uuidString)", isDirectory: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        return ProblemLog(folder: folder)
    }

    func testTheLogKeepsTheNewestTwentyWithinNinetyDays() throws {
        let log = try temporaryLog()
        XCTAssertEqual(try log.all(), [])
        let old = report(.crash, at: now.addingTimeInterval(-100 * 86_400))
        try log.save([(old, Data("{}".utf8))], now: now)
        XCTAssertEqual(try log.all(), [], "past 90 days")
        XCTAssertFalse(FileManager.default.fileExists(atPath: log.file(old).path))

        let recent = (0..<22).map { report($0.isMultiple(of: 2) ? .crash : .hang, at: now.addingTimeInterval(-Double($0) * 3_600)) }
        try log.save(recent.map { ($0, Data("{\"n\":1}".utf8)) }, now: now)
        let kept = try log.all()
        XCTAssertEqual(kept.count, ProblemLog.keep)
        XCTAssertEqual(kept.map(\.id), recent.prefix(20).map(\.id), "newest first")
        XCTAssertEqual(try Data(contentsOf: log.file(kept[0])), Data("{\"n\":1}".utf8))
        XCTAssertFalse(FileManager.default.fileExists(atPath: log.file(recent[21]).path))
    }

    func testTheScreenIsRememberedAndClearedInTheBackground() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "problems-\(UUID().uuidString)"))
        ProblemLog.recordScreen("Train", defaults: defaults)
        XCTAssertEqual(ProblemLog.lastScreen(defaults: defaults), "Train")
        ProblemLog.recordScreen(nil, defaults: defaults)
        XCTAssertNil(ProblemLog.lastScreen(defaults: defaults))
        XCTAssertNil(ProblemLog.noteDismissed(defaults: defaults))
        ProblemLog.dismissNote(now: now, defaults: defaults)
        XCTAssertEqual(ProblemLog.noteDismissed(defaults: defaults), now)
    }

    func testTodaysNoteIsTheNewestCrashUntilDismissed() {
        let crash = report(.crash, at: now.addingTimeInterval(-10 * 3_600))
        let older = report(.crash, at: now.addingTimeInterval(-2 * 86_400))
        let hang = report(.hang, at: now.addingTimeInterval(-3_600))
        XCTAssertEqual(ProblemLog.noteReport([older, crash, hang], dismissed: nil, now: now), crash, "a freeze gets no note")
        XCTAssertNil(ProblemLog.noteReport([older, crash], dismissed: now.addingTimeInterval(-3_600), now: now))
        XCTAssertEqual(ProblemLog.noteReport([older], dismissed: now.addingTimeInterval(-3 * 86_400), now: now), older)
        XCTAssertNil(ProblemLog.noteReport([report(.crash, at: now.addingTimeInterval(-8 * 86_400))], dismissed: nil, now: now))
    }

    func testTheWordsSayWhatWhenAndWhere() {
        let crash = report(.crash, at: TestCalendar.date(2026, 12, 7, 21, 14))
        XCTAssertEqual(ProblemWords.title(crash), "Closed unexpectedly")
        XCTAssertEqual(ProblemWords.sub(crash, calendar: calendar), "Dec 7, 21:14 · build 56 · on the Lifts tab")
        XCTAssertEqual(ProblemWords.cause(crash), "A Swift check failed (a missing value or an index out of range) · EXC_BREAKPOINT, SIGTRAP")
        XCTAssertEqual(ProblemWords.noteTitle(crash, now: now, calendar: calendar), "FlowState closed unexpectedly last night")
        XCTAssertEqual(ProblemWords.noteSub(crash, calendar: calendar),
                       "21:14, on the Lifts tab. What you had saved is kept. The report is in Settings, under Problem reports.")
        let background = report(.crash, at: TestCalendar.date(2026, 12, 7, 9), tab: nil)
        XCTAssertEqual(ProblemWords.place(background), "in the background")
        XCTAssertEqual(ProblemWords.noteTitle(background, now: now, calendar: calendar), "FlowState closed unexpectedly yesterday")
        XCTAssertEqual(ProblemWords.noteTitle(report(.crash, at: TestCalendar.date(2026, 12, 8, 6)), now: now, calendar: calendar),
                       "FlowState closed unexpectedly earlier today")
        let killed = ProblemReport(id: UUID(), kind: .crash, at: now, build: nil, tab: nil, exception: 10, signal: 9,
                                   reason: "Watchdog timeout", hangSeconds: nil)
        XCTAssertEqual(ProblemWords.cause(killed), "iOS ended it: Watchdog timeout · EXC_CRASH, SIGKILL")
        func ended(_ reason: String) -> String? {
            ProblemWords.cause(ProblemReport(id: UUID(), kind: .crash, at: now, build: nil, tab: nil, exception: nil, signal: 9,
                                             reason: reason, hangSeconds: nil))
        }
        XCTAssertEqual(ended("<RBSTerminateContext| domain:10 code:0x8BADF00D explanation:scene-create watchdog>"),
                       "iOS ended it: it took too long to respond · SIGKILL")
        XCTAssertEqual(ended("<RBSTerminateContext| domain:15 code:0x1234 explanation:other>"),
                       "iOS ended it: no plain reason given (code 0x1234) · SIGKILL")
        let hang = report(.hang, at: now)
        XCTAssertEqual(ProblemWords.title(hang), "Stopped responding for 4 s")
        XCTAssertNil(ProblemWords.cause(hang))
        XCTAssertEqual(ProblemWords.count([]), "None")
        XCTAssertEqual(ProblemWords.count([crash, hang]), "2 in the last 90 days")
    }

    @MainActor
    func testTheDemoHasLastNightsCrashAndAFreeze() {
        let reports = DemoData.problems(now: now, calendar: calendar)
        XCTAssertEqual(reports.map(\.kind), [.crash, .hang])
        XCTAssertTrue(ProblemWords.noteSub(reports[0], calendar: calendar).hasPrefix("21:14, on the Lifts tab."))
    }
}
