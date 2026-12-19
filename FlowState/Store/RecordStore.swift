import Foundation
import SwiftData

/// A value FlowState owns, saved whole as one `StoredRecord` row. Conforming types live in their
/// feature folder and stay Foundation-only; new fields must be optional so older rows and
/// backups still decode.
protocol StoredValue: Codable, Equatable, Identifiable where ID == UUID {
    /// The row kind, unique per type and never changed once shipped.
    static var kind: String { get }
    /// The value's own date, used for range queries and ordering.
    var date: Date { get }
}

/// Reads and writes one kind of `StoredValue`. The only code that touches `StoredRecord`.
@MainActor
struct RecordStore<Value: StoredValue> {
    let context: ModelContext

    /// Every value of this kind, oldest first.
    func all() throws -> [Value] {
        let kind = Value.kind
        return try decode(FetchDescriptor<StoredRecord>(
            predicate: #Predicate { $0.kind == kind },
            sortBy: [SortDescriptor(\.date)]
        ))
    }

    /// Values dated inside `interval` (start included, end excluded), oldest first.
    func values(in interval: DateInterval) throws -> [Value] {
        let kind = Value.kind
        let start = interval.start
        let end = interval.end
        return try decode(FetchDescriptor<StoredRecord>(
            predicate: #Predicate { $0.kind == kind && $0.date >= start && $0.date < end },
            sortBy: [SortDescriptor(\.date)]
        ))
    }

    func value(_ id: UUID) throws -> Value? {
        try record(id).map { try JSONDecoder().decode(Value.self, from: $0.payload) }
    }

    /// Inserts or replaces the value with the same ID.
    func save(_ value: Value, now: Date = .now) throws {
        try stage(value, now: now)
        try context.save()
    }

    /// Validate and stage every row before committing any part of a grouped edit.
    func saveTogether(_ values: [Value], now: Date = .now) throws {
        try context.transaction {
            for value in values { try stage(value, now: now) }
        }
    }

    /// Commit all rows and consume exactly the version of the draft the editor opened.
    func saveTogether<Draft: StoredValue>(_ values: [Value], consuming draft: Draft, now: Date) throws {
        let drafts = RecordStore<Draft>(context: context)
        guard try drafts.value(draft.id) == draft, let row = try drafts.record(draft.id) else {
            throw CocoaError(.fileReadNoSuchFile)
        }
        try context.transaction {
            for value in values { try stage(value, now: now) }
            context.delete(row)
        }
    }

    private func stage(_ value: Value, now: Date) throws {
        let payload = try JSONEncoder().encode(value)
        if let existing = try record(value.id) {
            existing.date = value.date
            existing.payload = payload
            existing.updatedAt = now
        } else {
            context.insert(StoredRecord(key: Self.key(value.id), kind: Value.kind, date: value.date, payload: payload, updatedAt: now))
        }
    }

    func delete(_ id: UUID) throws {
        guard let existing = try record(id) else { return }
        context.delete(existing)
        try context.save()
    }

    static func key(_ id: UUID) -> String { "\(Value.kind)/\(id.uuidString)" }

    private func record(_ id: UUID) throws -> StoredRecord? {
        let key = Self.key(id)
        var descriptor = FetchDescriptor<StoredRecord>(predicate: #Predicate { $0.key == key })
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    /// A row that no longer decodes is an error, not a silent gap: tests keep old rows readable.
    private func decode(_ descriptor: FetchDescriptor<StoredRecord>) throws -> [Value] {
        let decoder = JSONDecoder()
        return try context.fetch(descriptor).map { try decoder.decode(Value.self, from: $0.payload) }
    }
}
