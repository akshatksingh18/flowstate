import Foundation
import SwiftData

/// Saves and reads daily summaries. A day with no data has no row, so an emptied day disappears
/// rather than showing stale numbers.
@MainActor
struct SummaryStore {
    let context: ModelContext

    func save(_ inputs: DailyInputs, now: Date = .now) throws {
        let existing = try record(for: inputs.day)
        guard inputs.hasData else {
            if let existing { context.delete(existing) }
            try context.save()
            return
        }
        let data = try JSONEncoder().encode(inputs)
        if let existing {
            existing.inputsVersion = DailyInputs.version
            existing.inputsData = data
            existing.updatedAt = now
        } else {
            context.insert(DailySummaryRecord(dayKey: inputs.day.key, inputsVersion: DailyInputs.version, inputsData: data, updatedAt: now))
        }
        try context.save()
    }

    /// The newest days first. Rows written by an older inputs version are skipped until the next
    /// sync recomputes them.
    func recent(limit: Int) throws -> [DailyInputs] {
        Self.decode(try recentRows(limit: limit))
    }

    /// The same days still encoded, so a long read can decode elsewhere.
    func recentRows(limit: Int) throws -> [Data] {
        var descriptor = FetchDescriptor<DailySummaryRecord>(sortBy: [SortDescriptor(\.dayKey, order: .reverse)])
        descriptor.fetchLimit = limit
        return try context.fetch(descriptor).filter { $0.inputsVersion == DailyInputs.version }.map(\.inputsData)
    }

    nonisolated static func decode(_ rows: [Data]) -> [DailyInputs] {
        rows.compactMap { try? JSONDecoder().decode(DailyInputs.self, from: $0) }
    }

    /// Days whose stored row was computed by an older `DailyInputs.version`.
    func outdatedDays() throws -> [Day] {
        let current = DailyInputs.version
        let descriptor = FetchDescriptor<DailySummaryRecord>(predicate: #Predicate { $0.inputsVersion != current })
        return try context.fetch(descriptor).compactMap { Day(key: $0.dayKey) }
    }

    private func record(for day: Day) throws -> DailySummaryRecord? {
        let key = day.key
        var descriptor = FetchDescriptor<DailySummaryRecord>(predicate: #Predicate { $0.dayKey == key })
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }
}
