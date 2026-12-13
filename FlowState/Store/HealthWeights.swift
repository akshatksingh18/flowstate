import Foundation
import SwiftData

/// A weight another app (a smart scale, the Health app) wrote to Apple Health. Read, never owned:
/// FlowState neither edits nor deletes it.
struct HealthWeight: Equatable, Sendable {
    let id: UUID
    let measuredAt: Date
    let kilograms: Double
    /// The app that wrote it, as Health names it.
    let source: String
}

/// A blood pressure another app (a cuff) wrote to Apple Health, in mmHg, read live when Body opens
/// and never stored.
struct BloodPressureReading: Equatable, Sendable {
    let measuredAt: Date
    let systolic: Double
    let diastolic: Double
    /// The app that wrote it, as Health names it.
    let source: String
}

/// A body-fat percentage another app (a smart scale) wrote to Apple Health, read live when Body
/// opens and never stored.
struct BodyFatReading: Equatable, Sendable {
    let measuredAt: Date
    /// 0 to 100.
    let percent: Double
    /// The app that wrote it, as Health names it.
    let source: String
}

/// The copy of other apps' weights, replaced whole from Apple Health on each sync. Backups leave
/// it out: a restore gets it back from Health.
@MainActor
struct HealthWeightStore {
    /// How far back the sync reads them: a year of Trends and a little more.
    static let days = 400

    let context: ModelContext

    /// Oldest first.
    func all() throws -> [HealthWeight] {
        try context.fetch(FetchDescriptor<HealthWeightRecord>(sortBy: [SortDescriptor(\.measuredAt)])).map {
            HealthWeight(id: $0.sampleID, measuredAt: $0.measuredAt, kilograms: $0.kilograms, source: $0.source)
        }
    }

    /// Replaces every row with `weights`; returns whether anything changed.
    @discardableResult
    func replace(with weights: [HealthWeight]) throws -> Bool {
        let sorted = weights.sorted { $0.measuredAt < $1.measuredAt }
        guard try all() != sorted else { return false }
        try context.delete(model: HealthWeightRecord.self)
        for weight in sorted {
            context.insert(HealthWeightRecord(sampleID: weight.id, measuredAt: weight.measuredAt, kilograms: weight.kilograms, source: weight.source))
        }
        try context.save()
        return true
    }
}
