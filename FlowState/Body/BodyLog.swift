import Foundation
import SwiftData

/// Body tracking's operations: weigh-ins (written to Apple Health), tape sessions, progress
/// photos and goal phases.
@MainActor
struct BodyLog {
    enum Failure: Error, Equatable {
        case implausibleWeight
        case implausibleMeasurement(BodySite)
        case emptyMeasurement
        case implausibleRate
        case endBeforeStart
    }

    let context: ModelContext
    var calendar: Calendar = .current

    private var weights: RecordStore<WeightReading> { RecordStore(context: context) }
    private var measurementsStore: RecordStore<BodyMeasurement> { RecordStore(context: context) }
    private var photosStore: RecordStore<ProgressPhoto> { RecordStore(context: context) }
    private var phasesStore: RecordStore<GoalPhase> { RecordStore(context: context) }

    // MARK: Weight

    /// The kilograms `value` in `unit` stands for, if it is a plausible adult weight.
    static func kilograms(_ value: Double, _ unit: MassUnit) throws -> Double {
        let kilograms = unit.kilograms(value)
        guard kilograms.isFinite, WeightReading.plausibleKilograms.contains(kilograms) else { throw Failure.implausibleWeight }
        return kilograms
    }

    /// Every weigh-in, oldest first.
    func readings() throws -> [WeightReading] {
        try weights.all()
    }

    @discardableResult
    func logWeight(_ value: Double, _ unit: MassUnit, at date: Date = .now) throws -> WeightReading {
        let reading = WeightReading(id: UUID(), day: Day(date, calendar: calendar), kilograms: try Self.kilograms(value, unit),
                                    enteredUnit: unit, measuredAt: date, revision: 1, healthRevision: nil)
        try weights.save(reading)
        return reading
    }

    /// Corrects a weigh-in's value and marks it for Health.
    func correctWeight(_ reading: WeightReading, to value: Double, _ unit: MassUnit) throws {
        var reading = reading
        reading.kilograms = try Self.kilograms(value, unit)
        reading.enteredUnit = unit
        reading.revision += 1
        try weights.save(reading)
    }

    func deleteWeight(_ id: UUID) throws {
        try weights.deleteRemovingFromHealth(id)
    }

    // MARK: Measurements

    /// Newest first.
    func measurements() throws -> [BodyMeasurement] {
        try measurementsStore.all().reversed()
    }

    /// Saves a tape session with values rounded to 0.01 in; each must be 5 to 80 in.
    func save(_ measurement: BodyMeasurement) throws {
        guard !measurement.inches.isEmpty else { throw Failure.emptyMeasurement }
        var measurement = measurement
        for site in BodySite.allCases {
            guard let value = measurement[site] else { continue }
            guard value.isFinite, BodyMeasurement.plausibleInches.contains(value) else { throw Failure.implausibleMeasurement(site) }
            measurement.inches[site.rawValue] = (value * 100).rounded() / 100
        }
        try measurementsStore.save(measurement)
    }

    func deleteMeasurement(_ id: UUID) throws {
        try measurementsStore.delete(id)
    }

    // MARK: Photos

    /// Oldest first, so a filmstrip reads left to right in time.
    func photos() throws -> [ProgressPhoto] {
        try photosStore.all()
    }

    @discardableResult
    func addPhoto(_ imageData: Data, pose: PhotoPose, takenAt date: Date = .now) throws -> ProgressPhoto {
        let photo = ProgressPhoto(id: UUID(), day: Day(date, calendar: calendar), pose: pose, takenAt: date,
                                  jpeg: try ProgressPhotoEncoder.encode(imageData))
        try photosStore.save(photo)
        return photo
    }

    func deletePhoto(_ id: UUID) throws {
        try photosStore.delete(id)
    }

    // MARK: Goal phases

    func phases() throws -> [GoalPhase] {
        try phasesStore.all()
    }

    func phase(on day: Day) throws -> GoalPhase? {
        BodyProgress.phase(on: day, in: try phases())
    }

    /// Starts a phase on `day`, replacing one that started the same day. `ratePerWeek` is
    /// signed (negative to lose); an end day before the start is refused.
    func setPhase(_ phase: GoalPhase.Phase, from day: Day, targetKilograms: Double? = nil, ratePerWeek: Double? = nil,
                  endDay: Day? = nil, note: String = "") throws {
        if let rate = ratePerWeek, !(rate.isFinite && abs(rate) <= GoalPhase.maximumRate) { throw Failure.implausibleRate }
        if let targetKilograms, !WeightReading.plausibleKilograms.contains(targetKilograms) { throw Failure.implausibleWeight }
        if let endDay, endDay <= day { throw Failure.endBeforeStart }
        let existing = try phases().first { $0.startDay == day }
        try phasesStore.save(GoalPhase(id: existing?.id ?? UUID(), phase: phase, startDay: day, targetKilograms: targetKilograms,
                                       note: note, ratePerWeek: ratePerWeek, endDay: endDay))
    }

    func deletePhase(_ id: UUID) throws {
        try phasesStore.delete(id)
    }
}

extension BodyLog.Failure: LocalizedError {
    var errorDescription: String? {
        switch self {
        case .implausibleWeight: "Weights between 30 and 300 kg are accepted."
        case let .implausibleMeasurement(site): "\(site.name) must be between 5 and 80 inches (13 and 203 cm)."
        case .emptyMeasurement: "Type at least one measurement."
        case .implausibleRate: "Rates up to 1.5 kg per week are accepted."
        case .endBeforeStart: "The end date must be after today."
        }
    }
}
