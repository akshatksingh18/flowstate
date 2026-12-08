import Foundation
import SwiftData

/// The night tags' operations: one record a night, removed when nothing is left on it.
@MainActor
struct TagLog {
    let context: ModelContext
    var calendar: Calendar = .current

    private var store: RecordStore<NightTags> { RecordStore(context: context) }

    func night(_ day: Day) throws -> NightTags? {
        let window = DateInterval(start: day.adding(days: -1, calendar: calendar).start(calendar: calendar),
                                  end: day.adding(days: 2, calendar: calendar).start(calendar: calendar))
        return try store.values(in: window).first { $0.day == day }
    }

    /// The records for the `days` nights ending on `day`, by day.
    func nights(endingOn day: Day, days: Int) throws -> [Day: NightTags] {
        let first = day.adding(days: 1 - days, calendar: calendar)
        let window = DateInterval(start: first.adding(days: -1, calendar: calendar).start(calendar: calendar),
                                  end: day.adding(days: 2, calendar: calendar).start(calendar: calendar))
        let found = try store.values(in: window).filter { $0.day >= first && $0.day <= day }
        return Dictionary(found.map { ($0.day, $0) }, uniquingKeysWith: { _, last in last })
    }

    func all() throws -> [NightTags] {
        try store.all()
    }

    /// Changes the night's record, making one if needed; returns the record as it was (nil when
    /// there was none), for Undo.
    @discardableResult
    func change(_ day: Day, now: Date = .now, _ edit: (inout NightTags) -> Void) throws -> NightTags? {
        let before = try night(day)
        var value = before ?? NightTags(day: day, updatedAt: now)
        edit(&value)
        value.updatedAt = now
        try put(value)
        return before
    }

    /// Puts a night back as it was: `value`, or no record when nil.
    func restore(_ value: NightTags?, on day: Day) throws {
        if let value {
            try put(value)
        } else if let current = try night(day) {
            try store.delete(current.id)
        }
    }

    private func put(_ value: NightTags) throws {
        if value.isEmpty { try store.delete(value.id) } else { try store.save(value, now: value.updatedAt) }
    }
}
