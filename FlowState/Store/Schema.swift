import Foundation
import SwiftData

/// The on-device store. Apple Health stays the source of Watch data: this store holds only what
/// FlowState owns or computes. Every owned value is a `StoredValue` row in `StoredRecord`, so a
/// new kind of value needs no schema change; a schema version is added only for a new table
/// (V3: weights other apps wrote to Apple Health).
enum SchemaV1: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(1, 0, 0) }
    static var models: [any PersistentModel.Type] { [DailySummaryRecord.self] }

    @Model
    final class DailySummaryRecord {
        @Attribute(.unique) var dayKey: String
        var inputsVersion: Int
        var inputsData: Data
        var updatedAt: Date

        init(dayKey: String, inputsVersion: Int, inputsData: Data, updatedAt: Date) {
            self.dayKey = dayKey
            self.inputsVersion = inputsVersion
            self.inputsData = inputsData
            self.updatedAt = updatedAt
        }
    }
}

enum SchemaV2: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(2, 0, 0) }
    static var models: [any PersistentModel.Type] { [DailySummaryRecord.self, StoredRecord.self] }

    /// One day's `DailyInputs`, computed from Apple Health and recomputable from it.
    @Model
    final class DailySummaryRecord {
        @Attribute(.unique) var dayKey: String
        var inputsVersion: Int
        var inputsData: Data
        var updatedAt: Date

        init(dayKey: String, inputsVersion: Int, inputsData: Data, updatedAt: Date) {
            self.dayKey = dayKey
            self.inputsVersion = inputsVersion
            self.inputsData = inputsData
            self.updatedAt = updatedAt
        }
    }

    /// One owned value (a food, a diary entry, a lift workout, a weight reading...) as JSON.
    /// `key` is `<kind>/<id>`; `date` is the value's own date, for range queries.
    @Model
    final class StoredRecord {
        @Attribute(.unique) var key: String
        var kind: String
        var date: Date
        @Attribute(.externalStorage) var payload: Data
        var updatedAt: Date

        init(key: String, kind: String, date: Date, payload: Data, updatedAt: Date) {
            self.key = key
            self.kind = kind
            self.date = date
            self.payload = payload
            self.updatedAt = updatedAt
        }
    }
}

enum SchemaV3: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(3, 0, 0) }
    static var models: [any PersistentModel.Type] { [DailySummaryRecord.self, StoredRecord.self, HealthWeightRecord.self] }

    /// One day's `DailyInputs`, computed from Apple Health and recomputable from it.
    @Model
    final class DailySummaryRecord {
        @Attribute(.unique) var dayKey: String
        var inputsVersion: Int
        var inputsData: Data
        var updatedAt: Date

        init(dayKey: String, inputsVersion: Int, inputsData: Data, updatedAt: Date) {
            self.dayKey = dayKey
            self.inputsVersion = inputsVersion
            self.inputsData = inputsData
            self.updatedAt = updatedAt
        }
    }

    /// One owned value (a food, a diary entry, a lift workout, a weight reading...) as JSON.
    /// `key` is `<kind>/<id>`; `date` is the value's own date, for range queries.
    @Model
    final class StoredRecord {
        @Attribute(.unique) var key: String
        var kind: String
        var date: Date
        @Attribute(.externalStorage) var payload: Data
        var updatedAt: Date

        init(key: String, kind: String, date: Date, payload: Data, updatedAt: Date) {
            self.key = key
            self.kind = kind
            self.date = date
            self.payload = payload
            self.updatedAt = updatedAt
        }
    }

    /// A weight another app wrote to Apple Health: a copy rebuilt from Health on each sync and
    /// left out of backups, since Health owns it.
    @Model
    final class HealthWeightRecord {
        @Attribute(.unique) var sampleID: UUID
        var measuredAt: Date
        var kilograms: Double
        var source: String

        init(sampleID: UUID, measuredAt: Date, kilograms: Double, source: String) {
            self.sampleID = sampleID
            self.measuredAt = measuredAt
            self.kilograms = kilograms
            self.source = source
        }
    }
}

typealias DailySummaryRecord = SchemaV3.DailySummaryRecord
typealias StoredRecord = SchemaV3.StoredRecord
typealias HealthWeightRecord = SchemaV3.HealthWeightRecord

enum FlowStateMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [SchemaV1.self, SchemaV2.self, SchemaV3.self] }
    static var stages: [MigrationStage] {
        [.lightweight(fromVersion: SchemaV1.self, toVersion: SchemaV2.self),
         .lightweight(fromVersion: SchemaV2.self, toVersion: SchemaV3.self)]
    }
}

enum Persistence {
    /// Local only: no CloudKit, since the app has no iCloud capability and nothing leaves the phone.
    /// `url` places the store file elsewhere, for tests that open an older store.
    static func makeContainer(inMemory: Bool = false, url: URL? = nil) throws -> ModelContainer {
        let schema = Schema(versionedSchema: SchemaV3.self)
        let configuration = url.map { ModelConfiguration(schema: schema, url: $0, cloudKitDatabase: .none) }
            ?? ModelConfiguration("FlowState", schema: schema, isStoredInMemoryOnly: inMemory, cloudKitDatabase: .none)
        return try ModelContainer(for: schema, migrationPlan: FlowStateMigrationPlan.self, configurations: [configuration])
    }
}
