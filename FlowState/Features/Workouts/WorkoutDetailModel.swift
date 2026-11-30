import Foundation

/// One workout's page: its stats from the stored record, and splits, zones and route from the
/// samples Health returns when the page opens.
struct WorkoutDetailModel: Equatable {
    struct Stat: Equatable {
        let value: String
        let label: String
    }

    let title: String
    let stats: [Stat]
    let splits: [WorkoutProgress.Split]
    /// Seconds in Z1–Z5; empty without heart rate or anchors.
    let zones: [Double]
    let zoneFootnote: String?

    static let zoneNames = ["Z1 easy", "Z2 steady", "Z3 brisk", "Z4 hard", "Z5 all-out"]
    let route: [RoutePoint]
    /// The fastest 5 km inside this workout.
    let bestFiveKm: Double?

    static func make(
        record: WorkoutRecord, day: Day, today: Day, detail: WorkoutDetail, anchors: Strain.Anchors?,
        units: Units = Units(), calendar: Calendar = .current
    ) -> WorkoutDetailModel {
        let when = day == today ? "today" : Format.shortDate(day, calendar: calendar)
        let seconds = record.end.timeIntervalSince(record.start)
        let metres = record.distance ?? detail.distance.last?.metres
        var stats: [Stat] = []
        if let metres, metres > 0 { stats.append(Stat(value: "\(units.distanceText(metres, digits: 2)) \(units.distanceName)", label: "Distance")) }
        stats.append(Stat(value: Format.elapsed(seconds), label: "Time"))
        if let metres, let pace = Format.pace(seconds: seconds, metres: metres, units: units) {
            stats.append(Stat(value: pace, label: "Pace /\(units.distanceName)"))
        }
        if let average = WorkoutProgress.averageHeartRate(detail.heartRate, end: record.end) {
            stats.append(Stat(value: Format.number(average), label: "Avg bpm"))
        }
        if let maximum = record.maxHeartRate { stats.append(Stat(value: Format.number(maximum), label: "Max bpm")) }
        if let climb = record.elevationGain { stats.append(Stat(value: "\(Format.number(climb)) m", label: "Climb")) }
        if let energy = record.activeEnergy { stats.append(Stat(value: units.energyText(energy), label: "\(units.energyName) (Apple)")) }

        let zones = anchors.map { WorkoutProgress.zones(detail.heartRate, end: record.end, anchors: $0) } ?? []
        let footnote = anchors.map {
            "How hard your heart worked, set by your resting (\(Format.number($0.restingHeartRate))) and maximum (\(Format.number($0.maximumHeartRate))) heart rate."
        }
        return WorkoutDetailModel(
            title: "\(Format.activity(record.activity)) · \(when) \(Format.clock(record.start, calendar: calendar))",
            stats: stats,
            splits: WorkoutProgress.splits(detail.distance, every: units.distance.metres),
            zones: zones.reduce(0, +) > 0 ? zones : [],
            zoneFootnote: footnote,
            route: detail.route,
            bestFiveKm: WorkoutProgress.bestEffort(detail.distance, metres: WorkoutsModel.effortMetres)
        )
    }

    /// "Fastest km: 5th." for the splits footer; nil with fewer than two full splits.
    static func fastestNote(_ splits: [WorkoutProgress.Split], units: Units = Units()) -> String? {
        let full = splits.enumerated().filter { $0.element.metres >= units.distance.metres }
        guard full.count >= 2, let fastest = full.min(by: { $0.element.pace < $1.element.pace }) else { return nil }
        return "Longer bar: faster. Fastest \(units.distanceName): \(Format.ordinal(fastest.offset + 1))."
    }
}
