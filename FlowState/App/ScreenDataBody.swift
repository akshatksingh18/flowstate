import Foundation
import SwiftData

/// The Body page's reads and writes: weigh-ins (Health's and a scale's), tape sessions, photos
/// and goal phases.
extension ScreenData {
    /// Everything the Body page shows: weigh-ins, tape sessions, photos, goal phases, and the
    /// food log's last four weeks for the scale check.
    struct BodyRecords: Equatable {
        var readings: [WeightReading]
        /// Newest first.
        var measurements: [BodyMeasurement]
        /// Oldest first.
        var photos: [ProgressPhoto]
        var phases: [GoalPhase]
        var scale: BodyProgress.ScaleCheck?
        var foodGoal: Double?
        var maintenance: Double?
        /// The food of the four weeks before today, by day.
        var food: [Day: NutrientTotals] = [:]
        var learned: LearnedMaintenance?

        static let empty = BodyRecords(readings: [], measurements: [], photos: [], phases: [], scale: nil, foodGoal: nil, maintenance: nil)
    }

    func body(on day: Day, profile: Profile, history: [DailyInputs], calendar: Calendar = .current) -> BodyRecords {
        read("Body") { context in
            let body = BodyLog(context: context, calendar: calendar)
            let food = FoodLog(context: context, calendar: calendar)
            let book = try energyBook(context, profile: profile, history: history, calendar: calendar)
            let readings = book.readings
            var eaten: [Day: Double] = [:]
            var estimates: [Day: Double] = [:]
            // The four weeks before today: today's food and burn are still adding up.
            let first = day.adding(days: -BodyProgress.trendDays, calendar: calendar), yesterday = day.adding(days: -1, calendar: calendar)
            let past = try food.entries(endingOn: day, days: BodyProgress.trendDays + 2).filter {
                $0.day >= first && $0.day <= yesterday && !preferences.partial($0.day)
            }
            for (other, entries) in Dictionary(grouping: past, by: \.day) {
                eaten[other] = entries.compactMap(\.nutrients.energy).reduce(0, +)
                // Unmatched: the scale check tests the model against the scale the match comes from.
                estimates[other] = book.energy(other, entries: entries, offset: nil).0.value?.model
            }
            let learned = try learned(before: day, food, readings: readings, calendar: calendar)
            let window = try food.entries(endingOn: day.adding(days: -1, calendar: calendar), days: LearnedMaintenance.windowDays)
            let offset = Energy.offset(learned: learned, models: Array(book.models(before: day, food: window.filter {
                !preferences.partial($0.day)
            }).values))
            let today = book.energy(day, entries: try food.entries(on: day), offset: offset)
            return BodyRecords(readings: readings, measurements: try body.measurements(), photos: try body.photos(), phases: try body.phases(),
                               scale: BodyProgress.scaleCheck(eaten: eaten, maintenance: estimates),
                               foodGoal: try food.goal(on: day)?.targets.energy, maintenance: today.0.value?.total,
                               food: FoodDays.totals(past), learned: learned)
        } ?? .empty
    }

    /// Every weigh-in, other apps' from Apple Health included, oldest first.
    func weighIns() -> [WeightReading] {
        read("Weigh-ins") { try Self.weights($0) } ?? []
    }

    /// Every tape session, newest first.
    func bodyMeasurements() -> [BodyMeasurement] {
        read("Measurements") { try BodyLog(context: $0).measurements() } ?? []
    }

    /// FlowState's weigh-ins merged with the weights other apps wrote to Apple Health.
    static func weights(_ context: ModelContext, calendar: Calendar = .current) throws -> [WeightReading] {
        BodyProgress.merged(try BodyLog(context: context, calendar: calendar).readings(),
                            health: try HealthWeightStore(context: context).all(), calendar: calendar)
    }

    @discardableResult
    func logWeight(_ value: Double, _ unit: MassUnit, at date: Date) -> Bool {
        write("Saving the weigh-in") { _ = try BodyLog(context: $0).logWeight(value, unit, at: date) }
    }

    @discardableResult
    func correctWeight(_ reading: WeightReading, to value: Double, _ unit: MassUnit) -> Bool {
        write("Correcting the weigh-in") { context in
            let current = try RecordStore<WeightReading>(context: context).value(reading.id) ?? reading
            try BodyLog(context: context).correctWeight(current, to: value, unit)
        }
    }

    @discardableResult
    func deleteWeight(_ id: UUID) -> Bool {
        write("Deleting the weigh-in") { try BodyLog(context: $0).deleteWeight(id) }
    }

    @discardableResult
    func save(_ measurement: BodyMeasurement) -> Bool {
        write("Saving the measurements") { try BodyLog(context: $0).save(measurement) }
    }

    func deleteMeasurement(_ id: UUID) {
        write("Deleting the measurements") { try BodyLog(context: $0).deleteMeasurement(id) }
    }

    @discardableResult
    func addPhoto(_ data: Data, pose: PhotoPose, at date: Date) -> Bool {
        write("Saving the \(pose.rawValue) photo") { _ = try BodyLog(context: $0).addPhoto(data, pose: pose, takenAt: date) }
    }

    func deletePhoto(_ id: UUID) {
        write("Deleting the photo") { try BodyLog(context: $0).deletePhoto(id) }
    }

    @discardableResult
    func deletePhase(_ id: UUID) -> Bool {
        write("Removing the body goal") { try BodyLog(context: $0).deletePhase(id) }
    }

    /// Starts `phase` on `day`; `rate` is the kg per week to move, unsigned.
    @discardableResult
    func setPhase(_ phase: GoalPhase.Phase, from day: Day, goal: Double? = nil, rate: Double?, endDay: Day?) -> Bool {
        write("Saving the body goal") { context in
            try BodyLog(context: context).setPhase(phase, from: day, targetKilograms: phase == .maintain ? nil : goal,
                                                   ratePerWeek: GoalPhase.rate(rate, for: phase),
                                                   endDay: phase == .maintain ? nil : endDay)
        }
    }
}
