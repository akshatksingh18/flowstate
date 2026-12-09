import Foundation

/// The Apple Health quantities FlowState writes. Food nutrients share `Nutrient`'s raw values.
enum HealthField: String, CaseIterable, Codable {
    case energy, protein, carbs, fat, fiber, caffeine, bodyMass, water
}

/// One quantity to write, described without HealthKit so feature models stay Foundation-only.
/// `HealthWriteBack` turns it into an `HKQuantitySample`.
struct HealthSample: Equatable {
    let field: HealthField
    /// kcal for energy, grams for nutrients, mg for caffeine, kilograms for body mass, ml for water.
    let value: Double
    let date: Date
    let syncIdentifier: String
    let version: Int
    /// Shown in Health as the food's name; nil for non-food samples.
    let foodName: String?

    /// `flowstate.<kind>.<id>.<field>`: lets a sample be replaced or deleted later without
    /// remembering HealthKit's own sample IDs.
    static func syncIdentifier(kind: String, id: UUID, field: HealthField) -> String {
        "flowstate.\(kind).\(id.uuidString).\(field.rawValue)"
    }

    /// The field a sync identifier was built for, or nil if it is not one of ours.
    static func field(of syncIdentifier: String) -> HealthField? {
        guard syncIdentifier.hasPrefix("flowstate."), let last = syncIdentifier.split(separator: ".").last else { return nil }
        return HealthField(rawValue: String(last))
    }
}

/// A FlowState value that is also written to Apple Health. `revision` rises on every edit and
/// `healthRevision` is the revision Health last received, so a mismatch means a write is due.
/// Feature code only bumps `revision` and deletes through `deleteRemovingFromHealth`;
/// `HealthWriteBack` does the writing.
protocol HealthWritable: StoredValue {
    /// Every field this kind can ever write, so a delete also removes fields now unknown.
    static var healthFields: [HealthField] { get }
    var revision: Int { get set }
    var healthRevision: Int? { get set }
    /// The samples for the current revision; unknown values write nothing.
    var healthSamples: [HealthSample] { get }
}

extension HealthWritable {
    var needsHealthWrite: Bool { healthRevision != revision }

    static func syncIdentifiers(_ id: UUID) -> [String] {
        healthFields.map { HealthSample.syncIdentifier(kind: kind, id: id, field: $0) }
    }

    func sample(_ field: HealthField, _ value: Double?, at date: Date, foodName: String? = nil) -> HealthSample? {
        guard let value, value.isFinite, value >= 0 else { return nil }
        return HealthSample(
            field: field, value: value, date: date,
            syncIdentifier: HealthSample.syncIdentifier(kind: Self.kind, id: id, field: field),
            version: revision, foodName: foodName
        )
    }
}

/// Health samples still to delete after their value was deleted here. Kept until the delete
/// succeeds, so a locked phone only delays it.
struct HealthTombstone: StoredValue {
    static let kind = "healthTombstone"

    let id: UUID
    let syncIdentifiers: [String]
    let deletedAt: Date

    var date: Date { deletedAt }

    init(id: UUID = UUID(), syncIdentifiers: [String], deletedAt: Date = .now) {
        self.id = id
        self.syncIdentifiers = syncIdentifiers
        self.deletedAt = deletedAt
    }
}
