import Foundation

enum MassUnit: String, Codable, CaseIterable {
    case kg, lb

    static let poundsPerKilogram = 2.204_622_621_8

    func kilograms(_ value: Double) -> Double { self == .kg ? value : value / Self.poundsPerKilogram }
    func value(fromKilograms kilograms: Double) -> Double { self == .kg ? kilograms : kilograms * Self.poundsPerKilogram }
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

    var date: Date { measuredAt }

    var healthSamples: [HealthSample] {
        [sample(.bodyMass, kilograms, at: measuredAt)].compactMap { $0 }
    }
}

/// The tape sites, in the order they are measured.
enum BodySite: String, Codable, CaseIterable {
    case waistNavel, lowerBelly, hips, neck, chest, shoulders, upperArmRight, thighRight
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

    enum Phase: String, Codable, CaseIterable {
        case cut, maintain, bulk
    }

    let id: UUID
    var phase: Phase
    var startDay: Day
    /// Where the phase is meant to end, when set.
    var targetKilograms: Double?
    var note: String

    var date: Date { startDay.start() }
}
