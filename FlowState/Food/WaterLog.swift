import Foundation
import SwiftData

/// Saving, reading and deleting water drinks. A deleted drink Health already has leaves a tombstone,
/// so its sample goes too.
@MainActor
struct WaterLog {
    let context: ModelContext
    var calendar: Calendar = .current

    private var store: RecordStore<WaterDrink> { RecordStore(context: context) }

    /// Adds `millilitres` to `day`, at `now` when it falls on that day, else at its noon.
    func add(_ millilitres: Double, on day: Day, now: Date = .now) throws -> WaterDrink {
        let drink = WaterDrink(drankAt: WaterAmounts.time(on: day, now: now, calendar: calendar), millilitres: millilitres)
        try store.save(drink)
        return drink
    }

    /// The day's drinks, oldest first.
    func drinks(on day: Day) throws -> [WaterDrink] {
        try store.values(in: DateInterval(start: day.start(calendar: calendar), end: day.adding(days: 1, calendar: calendar).start(calendar: calendar)))
    }

    func delete(_ id: UUID) throws {
        try store.deleteRemovingFromHealth(id)
    }
}
