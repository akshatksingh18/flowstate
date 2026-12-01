import Foundation

/// Whether Today asks for this morning's weight, and the number it starts from. Pure.
struct MorningWeight: Equatable {
    let last: WeightReading
    let unit: MassUnit
    /// The last weigh-in in `unit`, to the tenth.
    let start: Double

    /// Four in the morning to noon.
    static let hours = 4..<12

    /// Nil outside the morning, once weighed in today, and before the first weigh-in.
    static func current(_ readings: [WeightReading], preferred: MassUnit?, now: Date, calendar: Calendar = .current) -> MorningWeight? {
        guard hours.contains(calendar.component(.hour, from: now)),
              let last = readings.max(by: { $0.measuredAt < $1.measuredAt }),
              last.day < Day(now, calendar: calendar) else { return nil }
        let unit = BodyProgress.displayUnit(readings, preferred: preferred)
        return MorningWeight(last: last, unit: unit, start: (unit.value(fromKilograms: last.kilograms) * 10).rounded() / 10)
    }

    static func stepped(_ value: Double, by step: Double) -> Double {
        max(0, ((value + step) * 10).rounded() / 10)
    }
}
