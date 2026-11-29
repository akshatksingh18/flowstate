import Foundation
import SwiftData

/// The on-device store, versioned from the start so later models (food, lifts, body) arrive as
/// planned migrations instead of a reset. Apple Health stays the source of Watch data: this store
/// holds only what FlowState owns or computes.
enum SchemaV1: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(1, 0, 0) }
    static var models: [any PersistentModel.Type] { [DailySummaryRecord.self] }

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
}

typealias DailySummaryRecord = SchemaV1.DailySummaryRecord

enum FlowStateMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [SchemaV1.self] }
    static var stages: [MigrationStage] { [] }
}

enum Persistence {
    /// Local only: no CloudKit, since the app has no iCloud capability and nothing leaves the phone.
    static func makeContainer(inMemory: Bool = false) throws -> ModelContainer {
        let schema = Schema(versionedSchema: SchemaV1.self)
        let configuration = ModelConfiguration(
            "FlowState",
            schema: schema,
            isStoredInMemoryOnly: inMemory,
            cloudKitDatabase: .none
        )
        return try ModelContainer(for: schema, migrationPlan: FlowStateMigrationPlan.self, configurations: [configuration])
    }
}
