import Foundation

enum MassUnit: String, Codable, CaseIterable {
    case kg, lb

    static let poundsPerKilogram = 2.204_622_621_8

    func kilograms(_ value: Double) -> Double { self == .kg ? value : value / Self.poundsPerKilogram }
    func value(fromKilograms kilograms: Double) -> Double { self == .kg ? kilograms : kilograms * Self.poundsPerKilogram }
}

extension Preferences {
    /// The unit weights are shown in, or nil to show each in the unit it was weighed in.
    var massUnit: MassUnit? { weightUnit.flatMap(MassUnit.init(rawValue:)) }
}

/// One weigh-in, written to Apple Health as body mass. A day can hold several; the day's
/// weight is its first, taken on waking.
struct WeightReading: HealthWritable {
    static let kind = "weightReading"
    static let plausibleKilograms = 30.0...300.0
    static let healthFields: [HealthField] = [.bodyMass]

    let id: UUID
    var day: Day
    var kilograms: Double
    /// The unit it was entered in, so it is shown back the same way.
    var enteredUnit: MassUnit
    var measuredAt: Date
    var revision: Int
    var healthRevision: Int?
    /// The app that wrote it to Apple Health, for a weight read from another app; nil for
    /// FlowState's own. Such a reading is never saved here, corrected or deleted.
    var source: String? = nil

    var date: Date { measuredAt }

    var healthSamples: [HealthSample] {
        [sample(.bodyMass, kilograms, at: measuredAt)].compactMap { $0 }
    }
}

/// The tape sites, in the order they are measured.
enum BodySite: String, Codable, CaseIterable {
    case waistNavel, lowerBelly, hips, neck, chest, shoulders, upperArmRight, thighRight

    var name: String {
        switch self {
        case .waistNavel: "Waist at navel"
        case .lowerBelly: "Lower belly"
        case .hips: "Hips"
        case .neck: "Neck"
        case .chest: "Chest"
        case .shoulders: "Shoulders"
        case .upperArmRight: "Upper arm, right"
        case .thighRight: "Thigh, right"
        }
    }
}

/// One tape session: inches by site. Stored by raw site name, so a site added later or
/// removed from the list is carried, not dropped.
struct BodyMeasurement: StoredValue {
    static let kind = "bodyMeasurement"
    static let plausibleInches = 5.0...80.0

    let id: UUID
    var day: Day
    var recordedAt: Date
    var inches: [String: Double]

    var date: Date { recordedAt }

    init(id: UUID = UUID(), day: Day, recordedAt: Date, inches: [BodySite: Double]) {
        self.id = id
        self.day = day
        self.recordedAt = recordedAt
        self.inches = Dictionary(uniqueKeysWithValues: inches.map { ($0.key.rawValue, $0.value) })
    }

    subscript(site: BodySite) -> Double? { inches[site.rawValue] }
}

enum PhotoPose: String, Codable, CaseIterable {
    case front, side, back

    var name: String { rawValue.capitalized }
}

/// A progress photo, kept only in FlowState (never in the photo library or Health). `jpeg` is
/// re-encoded with every metadata field stripped (`ProgressPhotoEncoder`).
struct ProgressPhoto: StoredValue {
    static let kind = "progressPhoto"

    let id: UUID
    var day: Day
    var pose: PhotoPose
    var takenAt: Date
    var jpeg: Data

    var date: Date { takenAt }
}

/// What the body goal is from a day onward. Earlier days keep the phase they had.
struct GoalPhase: StoredValue {
    static let kind = "goalPhase"
    /// The fastest planned change accepted, in kg per week.
    static let maximumRate = 1.5

    enum Phase: String, Codable, CaseIterable {
        case cut, maintain, bulk
    }

    let id: UUID
    var phase: Phase
    var startDay: Day
    /// Where the phase is meant to end, when set.
    var targetKilograms: Double?
    var note: String
    /// The planned change in kg per week: negative for a cut, positive for a bulk.
    var ratePerWeek: Double?
    /// The last day of the phase, when it has one.
    var endDay: Day?

    init(id: UUID = UUID(), phase: Phase, startDay: Day, targetKilograms: Double? = nil, note: String = "",
         ratePerWeek: Double? = nil, endDay: Day? = nil) {
        self.id = id
        self.phase = phase
        self.startDay = startDay
        self.targetKilograms = targetKilograms
        self.note = note
        self.ratePerWeek = ratePerWeek
        self.endDay = endDay
    }

    /// `magnitude` kg per week with the phase's sign; maintaining has no rate.
    static func rate(_ magnitude: Double?, for phase: Phase) -> Double? {
        guard let magnitude, magnitude.isFinite, magnitude > 0 else { return nil }
        switch phase {
        case .cut: return -magnitude
        case .bulk: return magnitude
        case .maintain: return nil
        }
    }

    var date: Date { startDay.start() }
}
