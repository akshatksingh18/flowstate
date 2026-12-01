import SwiftData
import XCTest
@testable import FlowState

final class AutoBackupTests: XCTestCase {
    private let calendar = TestCalendar.utc
    private let now = TestCalendar.date(2026, 11, 29, 8, 41)

    private func state(last: Date? = nil, mark: String? = nil, failure: String? = nil) -> AutoBackupState {
        AutoBackupState(place: "iCloud Drive", bookmark: Data(), last: last, bytes: nil, mark: mark, failure: failure)
    }

    func testDueOnceADayAndOnlyAfterAChange() {
        let yesterday = TestCalendar.date(2026, 11, 28, 22)
        XCTAssertTrue(state().isDue(mark: "a", now: now, calendar: calendar))
        XCTAssertTrue(state(last: yesterday, mark: "a").isDue(mark: "b", now: now, calendar: calendar))
        XCTAssertFalse(state(last: yesterday, mark: "a").isDue(mark: "a", now: now, calendar: calendar))
        XCTAssertFalse(state(last: now, mark: "a").isDue(mark: "b", now: now.addingTimeInterval(3_600), calendar: calendar))
        XCTAssertTrue(state(last: now, mark: "a", failure: "gone").isDue(mark: "a", now: now, calendar: calendar))
    }

    func testOnlyOldAutomaticBackupsAreDeleted() {
        let days = (1...7).map { AutoBackupState.fileName(Day(year: 2026, month: 11, day: $0)) }
        XCTAssertEqual(days.first, "FlowState-auto-2026-11-01.fsbackup")
        XCTAssertEqual(AutoBackupState.excess(days.shuffled() + ["FlowState-2026-10-01.fsbackup", "notes.txt"]), [days[1], days[0]])
        XCTAssertTrue(AutoBackupState.excess(Array(days.prefix(5))).isEmpty)
    }

    func testPlaces() {
        XCTAssertEqual(AutoBackupState.place(path: "/private/var/mobile/Library/Mobile Documents/com~apple~CloudDocs/Backups"), "iCloud Drive")
        XCTAssertEqual(AutoBackupState.place(path: "/private/var/mobile/Containers/Shared/AppGroup/X/File Provider Storage/Backups"), "On My iPhone")
        XCTAssertEqual(AutoBackupState.place(path: "/somewhere/Drive/FlowState"), "FlowState")
    }

    func testWords() {
        let us = Locale(identifier: "en_US")
        func sub(_ state: AutoBackupState?) -> String {
            SettingsModel.autoBackupSub(state, now: now, calendar: calendar, locale: us)
        }
        XCTAssertEqual(sub(nil), "Off. Pick a folder once, then nothing to remember.")
        XCTAssertEqual(sub(state()), "Starts the next time you open FlowState")
        XCTAssertEqual(sub(state(failure: "The folder is gone.")), "Stopped. The folder is gone.")
        var made = state(last: now)
        made.bytes = 24_000_000
        let line = sub(made)
        XCTAssertTrue(line.hasPrefix("Last one today at "), line)
        XCTAssertTrue(line.hasSuffix("keeps 5 · 24 MB"), line)
        XCTAssertEqual(SettingsModel.exportSub(lastExport: nil, automatic: true), "Make one by hand, any time")
    }

    // MARK: Running

    /// A password kept in memory, and its own defaults.
    @MainActor
    private func makeBackup(_ name: String = #function) throws -> (backup: AutoBackup, defaults: UserDefaults) {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defaults.removePersistentDomain(forName: name)
        addTeardownBlock { defaults.removePersistentDomain(forName: name) }
        let box = Box()
        let password = PasswordStore(read: { box.text }, save: { box.text = $0 }, delete: { box.text = nil })
        return (AutoBackup(state: nil, defaults: defaults, password: password, iterations: 100_000), defaults)
    }

    private final class Box { var text: String? }

    private func makeFolder() throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        return folder
    }

    @MainActor
    func testTurningOnWritesABackupThatRestores() async throws {
        let container = try Persistence.makeContainer(inMemory: true)
        try FoodLog(context: container.mainContext).save(Food(name: "Oats", nutrientsPerBase: Nutrients(energy: 389)))
        let folder = try makeFolder()
        let (backup, defaults) = try makeBackup()

        let problem = await backup.turnOn(try AutoBackupFolder.choose(folder), password: "long enough", container, now: now)
        XCTAssertNil(problem)
        let names = try FileManager.default.contentsOfDirectory(atPath: folder.path)
        XCTAssertEqual(names.count, 1)
        XCTAssertEqual(Backup.lastExport(defaults), now)
        XCTAssertEqual(AutoBackup.stored(in: defaults), backup.state)
        XCTAssertNil(backup.state?.failure)

        let file = try Data(contentsOf: folder.appendingPathComponent(try XCTUnwrap(names.first)))
        XCTAssertEqual(backup.state?.bytes, file.count)
        let other = try Persistence.makeContainer(inMemory: true)
        let summary = try Backup.restore(file, passphrase: "long enough", into: other.mainContext)
        XCTAssertEqual(summary.records, 1)

        // Nothing changed, so the next day writes nothing; after a change it does.
        let tomorrow = now.addingTimeInterval(86_400)
        await backup.run(container, now: tomorrow)
        XCTAssertEqual(backup.state?.last, now)
        try FoodLog(context: container.mainContext).save(Food(name: "Eggs", nutrientsPerBase: Nutrients(energy: 72)))
        await backup.run(container, now: tomorrow)
        XCTAssertEqual(backup.state?.last, tomorrow)

        XCTAssertNil(backup.turnOff())
        XCTAssertNil(AutoBackup.stored(in: defaults))
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: folder.path).count, 2)
    }

    @MainActor
    func testAMissingFolderStopsItAndAnotherStartsItAgain() async throws {
        let container = try Persistence.makeContainer(inMemory: true)
        let folder = try makeFolder()
        let (backup, _) = try makeBackup()
        let first = await backup.turnOn(try AutoBackupFolder.choose(folder), password: "long enough", container, now: now)
        XCTAssertNil(first)

        try FileManager.default.removeItem(at: folder)
        await backup.run(container, always: true, now: now)
        XCTAssertEqual(backup.state?.failure, AutoBackupFolder.Failure.gone.errorDescription)

        let moved = await backup.move(to: try AutoBackupFolder.choose(try makeFolder()), container, now: now)
        XCTAssertNil(moved)
        XCTAssertNil(backup.state?.failure)
    }
}
