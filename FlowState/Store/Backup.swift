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

/// Export and restore of the whole store through `BackupCrypto`; Settings saves the file to Files
/// and picks one to restore.
@MainActor
enum Backup {
    enum Failure: Error, Equatable {
        case newerFormat(Int)
    }

    /// When this iPhone last exported a backup. Kept outside the store, so a restore never
    /// overwrites it with the backup's own history.
    static let lastExportKey = "backupLastExport"

    static func lastExport(_ defaults: UserDefaults = .standard) -> Date? {
        defaults.object(forKey: lastExportKey) as? Date
    }

    static func recordExport(_ date: Date = .now, _ defaults: UserDefaults = .standard) {
        defaults.set(date, forKey: lastExportKey)
    }

    /// What a failed export or restore tells the user.
    nonisolated static func message(_ error: Error) -> String {
        if let failure = error as? BackupCrypto.Failure {
            return switch failure {
            case .passphraseTooShort: "The password needs at least \(BackupCrypto.minimumPassphraseLength) characters."
            case .notABackup: "That file isn't a FlowState backup."
            case let .unsupportedFormat(format):
                "That backup uses encryption format \(format), which this version can't read. Update FlowState first."
            case .wrongPassphraseOrDamaged: "Wrong password, or the file is damaged. Nothing was changed."
            case .keyDerivationFailed: "The password couldn't be turned into a key. Try again."
            }
        }
        if case let .newerFormat(format)? = error as? Failure {
            return "That backup is format \(format), newer than this version reads. Update FlowState first."
        }
        return error.localizedDescription
    }

    struct RestoreSummary: Equatable {
        let createdAt: Date
        let dailySummaries: Int
        let records: Int
        var newest: Date? = nil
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

    nonisolated static func preview(_ file: Data, passphrase: String) throws -> RestoreSummary {
        let snapshot = try JSONDecoder().decode(BackupSnapshot.self, from: BackupCrypto.open(file, passphrase: passphrase))
        guard snapshot.format <= BackupSnapshot.currentFormat else { throw Failure.newerFormat(snapshot.format) }
        return RestoreSummary(createdAt: snapshot.createdAt, dailySummaries: snapshot.dailySummaries.count,
                              records: snapshot.records.count, newest: snapshot.records.map(\.updatedAt).max())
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
