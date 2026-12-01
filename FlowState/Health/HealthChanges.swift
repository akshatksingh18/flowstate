import HealthKit

/// What changed in one Health type since an anchor, read in pages and reduced to days at once, so a
/// first sync never holds every sample in memory.
enum HealthChanges {
    static let pageSize = 5_000

    struct Result {
        let days: Set<Day>
        let hasDeletions: Bool
        let anchor: HKQueryAnchor?
    }

    static func read(
        _ type: HKSampleType, since epoch: Date, anchor: HKQueryAnchor?, store: HKHealthStore = HealthCatalog.store
    ) async throws -> Result {
        let predicate = HKQuery.predicateForSamples(withStart: epoch, end: nil)
        var affected = AffectedDays()
        var hasDeletions = false
        var anchor = anchor
        while true {
            let page = try await HKAnchoredObjectQueryDescriptor(
                predicates: [.sample(type: type, predicate: predicate)], anchor: anchor, limit: pageSize
            ).result(for: store)
            anchor = page.newAnchor
            for sample in page.addedSamples { affected.insert(start: sample.startDate, end: sample.endDate) }
            if !page.deletedObjects.isEmpty { hasDeletions = true }
            if page.addedSamples.isEmpty, page.deletedObjects.isEmpty { break }
        }
        return Result(days: affected.days, hasDeletions: hasDeletions, anchor: anchor)
    }
}
