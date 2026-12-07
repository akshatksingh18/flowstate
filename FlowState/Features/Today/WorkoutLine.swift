import Foundation

/// One workout as a row: name and time, distance, duration and pace, and its strain when the
/// day's Strain is ready.
struct WorkoutLine: Equatable {
    let label: String
    let sub: String
    let strain: Double?

    /// `strain`'s workouts are in the same order as `records` (both come from the day's inputs).
    static func lines(_ records: [WorkoutRecord], strain: Strain?, units: Units = Units(), calendar: Calendar = .current,
                      detailed: Bool = false) -> [WorkoutLine] {
        records.enumerated().map { index, record in
            let scored = strain.flatMap { index < $0.workouts.count ? $0.workouts[index] : nil }
            let name = Format.activity(record.activity)
            let time = detailed
                ? "\(Format.clock(record.start, calendar: calendar))–\(Format.clock(record.end, calendar: calendar))"
                : Format.clock(record.start, calendar: calendar)
            var parts: [String] = []
            if detailed {
                if let scored { parts.append("\(scored.minutes) min of heart rate") }
                if let maximum = record.maxHeartRate { parts.append("max \(Format.number(maximum)) bpm") }
            } else {
                let seconds = record.end.timeIntervalSince(record.start)
                if let metres = record.distance, metres > 0 {
                    parts.append("\(units.distanceText(metres, digits: 2)) \(units.distanceName)")
                    parts.append(Format.elapsed(seconds))
                    if let pace = Format.pace(seconds: seconds, metres: metres, units: units) {
                        parts.append("\(pace) /\(units.distanceName)")
                    }
                } else {
                    parts.append(Format.elapsed(seconds))
                }
            }
            if parts.isEmpty { parts.append(Format.elapsed(record.end.timeIntervalSince(record.start))) }
            return WorkoutLine(label: "\(name) · \(time)", sub: parts.joined(separator: " · "), strain: scored?.strain)
        }
    }
}
