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

    /// The unit tape measurements are typed and shown in; they are stored in inches either way.
    enum LengthUnit: String, Codable, CaseIterable {
        case inch = "in"
        case cm

        static let centimetresPerInch = 2.54

        func value(fromInches inches: Double) -> Double { self == .inch ? inches : inches * Self.centimetresPerInch }
        func inches(_ value: Double) -> Double { self == .inch ? value : value / Self.centimetresPerInch }
    }

    var id: UUID = Preferences.singletonID
    /// The week's first day, 1 Sunday ... 7 Saturday.
    var weekStart: Int?
    var bankSpread: BankSpread?
    var sleepTargetMinutes: Int?
    /// Whether logged food and weigh-ins are written to Apple Health; nil means yes.
    var writeFoodToHealth: Bool?
    var writeWeightToHealth: Bool?
    /// The raw value of the mass unit weights are shown in; nil shows each in the unit it was weighed in.
    var weightUnit: String?
    var lengthUnit: LengthUnit?
    var distanceUnit: DistanceUnit?
    var energyUnit: EnergyUnit?
    /// The first day of the week whose goal check-in was answered.
    var checkInWeek: Day?
    /// The first day Today's way-back card may show again after "Not now".
    var wayBackHiddenUntil: Day?

    var date: Date { .distantPast }

    /// Monday unless set.
    var weekday: Int { weekStart.flatMap { (1...7).contains($0) ? $0 : nil } ?? 2 }
    var spread: BankSpread { bankSpread ?? .even }
    var writesFood: Bool { writeFoodToHealth ?? true }
    var writesWeight: Bool { writeWeightToHealth ?? true }
    var length: LengthUnit { lengthUnit ?? .inch }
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
