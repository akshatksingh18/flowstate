import Foundation
import SwiftData

/// Everything FlowState owns, as one versioned document: the daily summaries and every
/// `StoredRecord` row, so a new `StoredValue` kind is backed up with no change here. A new
/// SwiftData model adds its rows here in the same change that adds it. Format 1 files (no
/// records) still restore.
struct BackupSnapshot: Codable, Equatable {
    static let currentFormat = 2

    struct Summary: Codable, Equatable {
        let dayKey: String
        let inputsVersion: Int
        let inputsData: Data
        let updatedAt: Date
    }

    struct Record: Codable, Equatable {
        let key: String
        let kind: String
        let date: Date
        let payload: Data
        let updatedAt: Date
    }

    let format: Int
    let createdAt: Date
    let appVersion: String
    let dailySummaries: [Summary]
    let records: [Record]

    init(format: Int, createdAt: Date, appVersion: String, dailySummaries: [Summary], records: [Record]) {
        self.format = format
        self.createdAt = createdAt
        self.appVersion = appVersion
        self.dailySummaries = dailySummaries
        self.records = records
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        format = try container.decode(Int.self, forKey: .format)
        createdAt = try container.decode(Date.self, forKey: .createdAt)
        appVersion = try container.decode(String.self, forKey: .appVersion)
        dailySummaries = try container.decode([Summary].self, forKey: .dailySummaries)
        records = try container.decodeIfPresent([Record].self, forKey: .records) ?? []
    }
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
        let records: Int
    }

    static func snapshot(_ context: ModelContext, now: Date = .now, appVersion: String = Bundle.main.versionString) throws -> BackupSnapshot {
        let summaries = try context.fetch(FetchDescriptor<DailySummaryRecord>(sortBy: [SortDescriptor(\.dayKey)]))
        let records = try context.fetch(FetchDescriptor<StoredRecord>(sortBy: [SortDescriptor(\.key)]))
        return BackupSnapshot(
            format: BackupSnapshot.currentFormat,
            createdAt: now,
            appVersion: appVersion,
            dailySummaries: summaries.map {
                .init(dayKey: $0.dayKey, inputsVersion: $0.inputsVersion, inputsData: $0.inputsData, updatedAt: $0.updatedAt)
            },
            records: records.map {
                .init(key: $0.key, kind: $0.kind, date: $0.date, payload: $0.payload, updatedAt: $0.updatedAt)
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
            try context.delete(model: StoredRecord.self)
            for row in snapshot.dailySummaries {
                context.insert(DailySummaryRecord(dayKey: row.dayKey, inputsVersion: row.inputsVersion, inputsData: row.inputsData, updatedAt: row.updatedAt))
            }
            for row in snapshot.records {
                context.insert(StoredRecord(key: row.key, kind: row.kind, date: row.date, payload: row.payload, updatedAt: row.updatedAt))
            }
        }
        try context.save()
        return RestoreSummary(createdAt: snapshot.createdAt, dailySummaries: snapshot.dailySummaries.count, records: snapshot.records.count)
    }

    /// A file name that sorts by date, for example `FlowState-2026-11-28.fsbackup`.
    static func fileName(now: Date = .now) -> String {
        "FlowState-\(Day(now).key).fsbackup"
    }
}
