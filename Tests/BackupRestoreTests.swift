import SwiftData
import XCTest
@testable import FlowState

/// The restore drill: a full demo store, exported and restored into a fresh one, comes back with
/// every value FlowState owns, field by field.
///
/// Deliberately not in the backup, so not compared:
/// - other apps' weights (`HealthWeightRecord`): Health owns them and the next sync rebuilds them;
/// - problem reports (`ProblemLog`): files in Application Support, never in the store;
/// - sync anchors, the last export's date and per-phone switches kept in UserDefaults.
/// Daily summaries are computed and recomputable from Health, but the file carries them, so their
/// rows are compared with the rest.
@MainActor
final class BackupRestoreTests: XCTestCase {
    private let calendar = TestCalendar.utc
    private let today = Day(year: 2026, month: 12, day: 7)
    private let now = TestCalendar.date(2026, 12, 7, 18)
    private let passphrase = "a long passphrase"

    /// Every owned kind. A kind the store holds but this list lacks fails the drill until it is added.
    private let ownedKinds: Set<String> = [
        Food.kind, FoodEntry.kind, SavedMeal.kind, NutritionGoal.kind, FoodWord.kind, MealList.kind, Recipe.kind,
        LiftSplit.kind, LiftWorkout.kind, ExerciseNote.kind,
        WeightReading.kind, BodyMeasurement.kind, ProgressPhoto.kind, GoalPhase.kind,
        TreadmillSession.kind, NightTags.kind, WaterDrink.kind, Preferences.kind, HealthTombstone.kind,
    ]

    private struct Row: Equatable {
        let key: String
        let kind: String
        let date: Date
        let payload: Data
        let updatedAt: Date
    }

    private struct SummaryRow: Equatable {
        let dayKey: String
        let inputsVersion: Int
        let inputsData: Data
        let updatedAt: Date
    }

    // Each test holds its containers: a context alone does not keep its container alive.
    private func rows(_ context: ModelContext) throws -> [Row] {
        try context.fetch(FetchDescriptor<StoredRecord>(sortBy: [SortDescriptor(\.key)])).map {
            Row(key: $0.key, kind: $0.kind, date: $0.date, payload: $0.payload, updatedAt: $0.updatedAt)
        }
    }

    private func summaries(_ context: ModelContext) throws -> [SummaryRow] {
        try context.fetch(FetchDescriptor<DailySummaryRecord>(sortBy: [SortDescriptor(\.dayKey)])).map {
            SummaryRow(dayKey: $0.dayKey, inputsVersion: $0.inputsVersion, inputsData: $0.inputsData, updatedAt: $0.updatedAt)
        }
    }

    /// The demo store plus the kinds the demo leaves out, and preferences away from their defaults.
    private func fullStore() throws -> ModelContainer {
        let container = try DemoData.makeContainer(today: today, now: now, calendar: calendar)
        let context = container.mainContext
        let food = try XCTUnwrap(RecordStore<Food>(context: context).all().first)
        try RecordStore<ProgressPhoto>(context: context).save(
            ProgressPhoto(id: UUID(), day: today, pose: .side, takenAt: now, jpeg: Data([0xFF, 0xD8, 0xFF, 0xD9])), now: now)
        try RecordStore<FoodWord>(context: context).save(FoodWord(id: UUID(), word: "oats", foodID: food.id, createdAt: now), now: now)
        try RecordStore<MealList>(context: context).save(MealList(slot: .breakfast, added: [food.id], removed: [UUID()], createdAt: now), now: now)
        try RecordStore<HealthTombstone>(context: context).save(
            HealthTombstone(syncIdentifiers: ["flowstate.foodEntry.\(UUID().uuidString).energy"], deletedAt: now), now: now)
        var preferences = try Preferences.load(context)
        preferences.weekStart = 1
        preferences.bankSpread = .whole
        preferences.sleepTargetMinutes = 480
        preferences.writeWeightToHealth = false
        preferences.weightUnit = MassUnit.lb.rawValue
        preferences.lengthUnit = .cm
        preferences.checkInWeek = today
        preferences.restDays = [today.adding(days: -3, calendar: calendar)]
        preferences.mealReminders = true
        preferences.ownTags = ["Sauna"]
        try preferences.save(context)
        return container
    }

    private func assertSame<Value: StoredValue>(_ type: Value.Type, _ source: ModelContext, _ target: ModelContext,
                                                file: StaticString = #filePath, line: UInt = #line) throws {
        // By ID: values sharing a date (foods saved together) have no fixed order between stores.
        func values(_ context: ModelContext) throws -> [Value] {
            try RecordStore<Value>(context: context).all().sorted { $0.id.uuidString < $1.id.uuidString }
        }
        let before = try values(source)
        XCTAssertFalse(before.isEmpty, "\(Value.kind) was not seeded", file: file, line: line)
        XCTAssertEqual(try values(target), before, "\(Value.kind) changed in the restore", file: file, line: line)
    }

    func testARestoreBringsBackEverythingTheAppOwns() throws {
        let sourceStore = try fullStore()
        let source = sourceStore.mainContext
        XCTAssertEqual(Set(try rows(source).map(\.kind)), ownedKinds, "the drill must seed and name every owned kind")
        XCTAssertFalse(try HealthWeightStore(context: source).all().isEmpty)

        let file = try Backup.export(source, passphrase: passphrase, iterations: 1_000, now: now)
        let targetStore = try Persistence.makeContainer(inMemory: true)
        let target = targetStore.mainContext
        let preview = try Backup.preview(file, passphrase: passphrase)
        XCTAssertEqual(preview.records, try rows(source).count)
        XCTAssertNotNil(preview.newest)
        XCTAssertTrue(try rows(target).isEmpty)
        let summary = try Backup.restore(file, passphrase: passphrase, into: target)

        XCTAssertEqual(summary.createdAt, now)
        XCTAssertEqual(summary.records, try rows(source).count)
        XCTAssertEqual(summary.dailySummaries, try summaries(source).count)
        XCTAssertEqual(try rows(target), try rows(source))
        XCTAssertEqual(try summaries(target), try summaries(source))

        try assertSame(Food.self, source, target)
        try assertSame(FoodEntry.self, source, target)
        try assertSame(SavedMeal.self, source, target)
        try assertSame(NutritionGoal.self, source, target)
        try assertSame(FoodWord.self, source, target)
        try assertSame(MealList.self, source, target)
        try assertSame(Recipe.self, source, target)
        try assertSame(LiftSplit.self, source, target)
        try assertSame(LiftWorkout.self, source, target)
        try assertSame(ExerciseNote.self, source, target)
        try assertSame(WeightReading.self, source, target)
        try assertSame(BodyMeasurement.self, source, target)
        try assertSame(ProgressPhoto.self, source, target)
        try assertSame(GoalPhase.self, source, target)
        try assertSame(TreadmillSession.self, source, target)
        try assertSame(NightTags.self, source, target)
        try assertSame(WaterDrink.self, source, target)
        try assertSame(HealthTombstone.self, source, target)
        try assertSame(Preferences.self, source, target)
        XCTAssertEqual(try Preferences.load(target), try Preferences.load(source))

        // Other apps' weights stay out: Health gives them back at the next sync.
        XCTAssertEqual(try HealthWeightStore(context: target).all(), [])
    }

    func testAWrongPassphraseFailsWithTheMessageShownAndChangesNothing() throws {
        let sourceStore = try fullStore()
        let file = try Backup.export(sourceStore.mainContext, passphrase: passphrase, iterations: 1_000, now: now)
        let targetStore = try Persistence.makeContainer(inMemory: true)
        let target = targetStore.mainContext
        let kept = Food(name: "Kept", nutrientsPerBase: .unknown)
        try RecordStore<Food>(context: target).save(kept, now: now)

        XCTAssertThrowsError(try Backup.restore(file, passphrase: "not the passphrase", into: target)) { error in
            XCTAssertEqual(error as? BackupCrypto.Failure, .wrongPassphraseOrDamaged)
            XCTAssertEqual(Backup.message(error), "Wrong password, or the file is damaged. Nothing was changed.")
        }
        XCTAssertEqual(try RecordStore<Food>(context: target).all(), [kept])
        XCTAssertEqual(try rows(target).count, 1)
    }
}
