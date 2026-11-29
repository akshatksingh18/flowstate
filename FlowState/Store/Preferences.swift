import Foundation
import SwiftData

/// Akshat's display and planning preferences, one stored value. Every field is optional so a
/// preference added later has a default and old rows still decode; the defaults live here.
struct Preferences: StoredValue {
    static let kind = "preferences"
    /// The one row's ID, so saving always replaces it.
    static let singletonID = UUID(uuidString: "6F6C1E0A-0000-4000-8000-000000000001") ?? UUID()

    enum BankSpread: String, Codable {
        /// The bank shared evenly over the days left.
        case even
        /// The whole bank available on any day.
        case whole
    }

    var id: UUID = Preferences.singletonID
    /// The week's first day, 1 Sunday ... 7 Saturday.
    var weekStart: Int?
    var bankSpread: BankSpread?
    var sleepTargetMinutes: Int?

    var date: Date { .distantPast }

    /// Monday unless set.
    var weekday: Int { weekStart.flatMap { (1...7).contains($0) ? $0 : nil } ?? 2 }
    var spread: BankSpread { bankSpread ?? .even }
    /// Seconds; eight hours unless set.
    var sleepTarget: TimeInterval {
        sleepTargetMinutes.flatMap { $0 > 0 ? TimeInterval($0) * 60 : nil } ?? SleepScore.defaultTarget
    }

    /// The saved preferences, or the defaults when none are saved.
    @MainActor
    static func load(_ context: ModelContext) throws -> Preferences {
        try RecordStore<Preferences>(context: context).value(singletonID) ?? Preferences()
    }

    @MainActor
    func save(_ context: ModelContext) throws {
        var value = self
        value.id = Self.singletonID
        try RecordStore<Preferences>(context: context).save(value)
    }
}
