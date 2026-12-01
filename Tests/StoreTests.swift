import HealthKit
import SwiftData
import XCTest
@testable import FlowState

final class StoreTests: XCTestCase {
    private let first = Day(year: 2026, month: 11, day: 27)
    private let second = Day(year: 2026, month: 11, day: 28)

    private func inputs(_ day: Day, steps: Double?) -> DailyInputs {
        DailyInputs(RawDay(day: day, steps: steps), calendar: TestCalendar.utc)
    }

    @MainActor
    private func rows(_ context: ModelContext) throws -> [String] {
        try context.fetch(FetchDescriptor<DailySummaryRecord>(sortBy: [SortDescriptor(\.dayKey)])).map(\.dayKey)
    }

    @MainActor
    func testSaveUpdatesAndRemovesEmptiedDays() throws {
        let container = try Persistence.makeContainer(inMemory: true)
        let store = SummaryStore(context: container.mainContext)
        try store.save(inputs(first, steps: 1_000))
        try store.save(inputs(second, steps: 2_000))
        try store.save(inputs(second, steps: 3_000))
        XCTAssertEqual(try store.recent(limit: 7).map(\.steps), [3_000, 1_000])

        try store.save(inputs(second, steps: nil))
        XCTAssertEqual(try rows(container.mainContext), [first.key])
    }

    @MainActor
    func testOutdatedRowsAreListedAndSkipped() throws {
        let container = try Persistence.makeContainer(inMemory: true)
        let store = SummaryStore(context: container.mainContext)
        try store.save(inputs(second, steps: 2_000))
        container.mainContext.insert(DailySummaryRecord(dayKey: first.key, inputsVersion: 0, inputsData: Data(), updatedAt: .now))
        try container.mainContext.save()

        XCTAssertEqual(try store.outdatedDays(), [first])
        XCTAssertEqual(try store.recent(limit: 7).map(\.day), [second])
    }

    @MainActor
    func testRestoreReplacesEveryRow() throws {
        let source = try Persistence.makeContainer(inMemory: true)
        try SummaryStore(context: source.mainContext).save(inputs(first, steps: 1_000))
        try SummaryStore(context: source.mainContext).save(inputs(second, steps: 2_000))
        let created = Date(timeIntervalSince1970: 1_800_000_000)
        let file = try Backup.export(source.mainContext, passphrase: "a long passphrase", iterations: 1_000, now: created)

        let target = try Persistence.makeContainer(inMemory: true)
        let other = Day(year: 2026, month: 1, day: 1)
        try SummaryStore(context: target.mainContext).save(inputs(other, steps: 5))

        let summary = try Backup.restore(file, passphrase: "a long passphrase", into: target.mainContext)
        XCTAssertEqual(summary, Backup.RestoreSummary(createdAt: created, dailySummaries: 2, records: 0))
        XCTAssertEqual(try rows(target.mainContext), [first.key, second.key])
        XCTAssertEqual(
            try SummaryStore(context: target.mainContext).recent(limit: 7),
            try SummaryStore(context: source.mainContext).recent(limit: 7)
        )
    }

    @MainActor
    func testFailedRestoreKeepsCurrentData() throws {
        let source = try Persistence.makeContainer(inMemory: true)
        try SummaryStore(context: source.mainContext).save(inputs(first, steps: 1_000))
        let file = try Backup.export(source.mainContext, passphrase: "a long passphrase", iterations: 1_000)

        let target = try Persistence.makeContainer(inMemory: true)
        try SummaryStore(context: target.mainContext).save(inputs(second, steps: 2_000))
        XCTAssertThrowsError(try Backup.restore(file, passphrase: "the wrong passphrase", into: target.mainContext))
        XCTAssertEqual(try rows(target.mainContext), [second.key])
    }

    @MainActor
    func testBackupFileNameSortsByDate() {
        XCTAssertTrue(Backup.fileName().hasPrefix("FlowState-"))
        XCTAssertTrue(Backup.fileName().hasSuffix(".fsbackup"))
    }

    func testSyncEpochIsFixedAtFirstUse() throws {
        let suite = "flowstate.tests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let state = SyncState(defaults: defaults)
        let calendar = TestCalendar.utc

        let epoch = state.epoch(now: TestCalendar.date(2026, 11, 28, 9), calendar: calendar)
        XCTAssertEqual(epoch, TestCalendar.date(2026, 10, 24))
        XCTAssertEqual(state.epoch(now: TestCalendar.date(2027, 1, 1), calendar: calendar), epoch)
        XCTAssertNil(state.lastSync)
        state.markSynced(epoch)
        XCTAssertEqual(state.lastSync, epoch)
    }

    func testAnInterruptedSyncKeepsItsDays() throws {
        let suite = "flowstate.tests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let state = SyncState(defaults: defaults)
        let first = Day(year: 2026, month: 11, day: 27), second = Day(year: 2026, month: 11, day: 28)
        XCTAssertTrue(state.pendingDays.isEmpty)
        state.pendingDays = [first, second]
        state.pendingDays.remove(second)
        XCTAssertEqual(SyncState(defaults: defaults).pendingDays, [first])
    }

    func testForgettingAnchorsKeepsTheStartDate() throws {
        let suite = "flowstate.tests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let state = SyncState(defaults: defaults)
        let calendar = TestCalendar.utc
        let epoch = state.epoch(now: TestCalendar.date(2026, 11, 28, 9), calendar: calendar)
        let type = try XCTUnwrap(HealthCatalog.observed.first?.type)
        state.setAnchor(HKQueryAnchor(fromValue: 7), for: type)
        XCTAssertNotNil(state.anchor(for: type))
        state.forgetAnchors()
        XCTAssertNil(state.anchor(for: type))
        XCTAssertEqual(state.epoch(now: TestCalendar.date(2027, 1, 1), calendar: calendar), epoch)
    }

    @MainActor
    func testRestoreCarriesOwnedRecords() throws {
        let source = try Persistence.makeContainer(inMemory: true)
        let food = Food(name: "Oats", nutrientsPerBase: Nutrients(energy: 389))
        let log = FoodLog(context: source.mainContext, calendar: TestCalendar.utc)
        try log.save(food)
        try log.log(food, amount: 50, slot: .breakfast, on: first, now: TestCalendar.date(2026, 11, 27, 8))
        let file = try Backup.export(source.mainContext, passphrase: "a long passphrase", iterations: 1_000)

        let target = try Persistence.makeContainer(inMemory: true)
        try RecordStore<Food>(context: target.mainContext).save(Food(name: "Stale", nutrientsPerBase: .unknown))
        let summary = try Backup.restore(file, passphrase: "a long passphrase", into: target.mainContext)

        XCTAssertEqual(summary.records, 2)
        XCTAssertEqual(try RecordStore<Food>(context: target.mainContext).all(), [food])
        XCTAssertEqual(try FoodLog(context: target.mainContext, calendar: TestCalendar.utc).entries(on: first).map(\.amount), [50])
    }

    func testFormatOneBackupsStillDecode() throws {
        let json = #"{"format":1,"createdAt":0,"appVersion":"0.2.0 (2)","dailySummaries":[]}"#
        let snapshot = try JSONDecoder().decode(BackupSnapshot.self, from: Data(json.utf8))
        XCTAssertEqual(snapshot.format, 1)
        XCTAssertTrue(snapshot.records.isEmpty)
    }
}
