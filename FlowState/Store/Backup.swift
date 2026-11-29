import Foundation
import SwiftData

/// Everything FlowState owns, as one versioned document. Each new owned model (food, lifts, body)
/// adds its rows here in the same change that adds the model, so a backup never misses data.
struct BackupSnapshot: Codable, Equatable {
    static let currentFormat = 1

    struct Summary: Codable, Equatable {
        let dayKey: String
        let inputsVersion: Int
        let inputsData: Data
        let updatedAt: Date
    }

    let format: Int
    let createdAt: Date
    let appVersion: String
    let dailySummaries: [Summary]
}

/// Export and restore of the whole store through `BackupCrypto`. The file picker UI comes with
/// the designed Settings screen (phase 3); this is the engine and its guarantees.
@MainActor
enum Backup {
    enum Failure: Error, Equatable {
        case newerFormat(Int)
    }

    struct RestoreSummary: Equatable {
        let createdAt: Date
        let dailySummaries: Int
    }

    static func snapshot(_ context: ModelContext, now: Date = .now, appVersion: String = Bundle.main.versionString) throws -> BackupSnapshot {
        let records = try context.fetch(FetchDescriptor<DailySummaryRecord>(sortBy: [SortDescriptor(\.dayKey)]))
        return BackupSnapshot(
            format: BackupSnapshot.currentFormat,
            createdAt: now,
            appVersion: appVersion,
            dailySummaries: records.map {
                .init(dayKey: $0.dayKey, inputsVersion: $0.inputsVersion, inputsData: $0.inputsData, updatedAt: $0.updatedAt)
            }
        )
    }

    static func export(_ context: ModelContext, passphrase: String, iterations: UInt32 = BackupCrypto.defaultIterations, now: Date = .now) throws -> Data {
        let json = try JSONEncoder().encode(snapshot(context, now: now))
        return try BackupCrypto.seal(json, passphrase: passphrase, iterations: iterations)
    }

    /// Decrypts and decodes the whole file before touching the store, then replaces every row in
    /// one transaction: a bad passphrase or damaged file leaves current data exactly as it was.
    static func restore(_ file: Data, passphrase: String, into context: ModelContext) throws -> RestoreSummary {
        let snapshot = try JSONDecoder().decode(BackupSnapshot.self, from: BackupCrypto.open(file, passphrase: passphrase))
        guard snapshot.format <= BackupSnapshot.currentFormat else { throw Failure.newerFormat(snapshot.format) }
        try context.transaction {
            try context.delete(model: DailySummaryRecord.self)
            for row in snapshot.dailySummaries {
                context.insert(DailySummaryRecord(dayKey: row.dayKey, inputsVersion: row.inputsVersion, inputsData: row.inputsData, updatedAt: row.updatedAt))
            }
        }
        try context.save()
        return RestoreSummary(createdAt: snapshot.createdAt, dailySummaries: snapshot.dailySummaries.count)
    }

    /// A file name that sorts by date, for example `FlowState-2026-11-28.fsbackup`.
    static func fileName(now: Date = .now) -> String {
        "FlowState-\(Day(now).key).fsbackup"
    }
}
