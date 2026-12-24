import Foundation

/// What a treadmill session's page shows, running or finished: the clock, calories, the settings
/// and each part. Pure.
struct TreadmillModel: Equatable {
    struct Part: Equatable {
        /// "0:00–10:00", or "10:00–now" while running.
        let time: String
        /// "3.0 mph · 5%", "60 steps/min".
        let setting: String
        /// kcal; nil without a weigh-in.
        let value: String?
    }

    let title: String
    let mode: TreadmillSession.Mode
    /// "22:00" elapsed.
    let clock: String
    /// "17:05–17:35"; "Started 17:05" while running.
    let span: String
    /// kcal so far; nil without a weigh-in.
    let kcal: String?
    /// "520 an hour at this pace" while running; nil when finished or without a weigh-in.
    let rate: String?
    /// "1.6 mi"; nil on a stair climber.
    let distance: String?
    /// The current speed in the chosen unit, "3.0"; nil on a stair climber.
    let speed: String?
    /// "mph" or "km/h".
    let speedUnit: String
    /// "5"; nil on a stair climber.
    let grade: String?
    /// "60"; stair climber only.
    let steps: String?
    /// The rails switch, walking only.
    let rails: Bool?
    let railsSub: String?
    let parts: [Part]

    /// Calories use the week's mean weight, so an older weigh-in is not enough.
    static let needsWeight = "Calories need a weigh-in from the last 7 days"

    static func make(_ session: TreadmillSession, kilograms: Double?, now: Date = .now, units: Units = Units(),
                     calendar: Calendar = .current, locale: Locale = .current) -> TreadmillModel {
        let end = session.endedAt ?? now
        let current = session.segments.last
        let mode = current?.mode ?? .walk
        let shown = session.isActive ? mode : session.mode(now: now)
        func kcal(_ value: Double) -> String { units.energyText(value, locale: locale) }
        func time(_ date: Date) -> String { Format.clock(date, calendar: calendar) }
        func offset(_ date: Date) -> String { clock(date.timeIntervalSince(session.startedAt)) }

        let spans = session.spans(until: now)
        let parts = spans.indices.map { index in
            let span = spans[index]
            let last = session.isActive && index == spans.count - 1
            return Part(time: "\(offset(span.interval.start))–\(last ? "now" : offset(span.interval.end))",
                        setting: setting(span.segment, units: units, locale: locale),
                        value: kilograms.map { kcal(Treadmill.perMinute(span.segment, kilograms: $0) * span.interval.duration / 60) })
        }
        let metres = Treadmill.metres(session, now: now)
        return TreadmillModel(
            title: Treadmill.title(shown), mode: mode,
            clock: clock(end.timeIntervalSince(session.startedAt)),
            span: session.isActive ? "Started \(time(session.startedAt))" : "\(time(session.startedAt))–\(time(end))",
            kcal: kilograms.map { kcal(Treadmill.kilocalories(session, kilograms: $0, now: now)) },
            rate: session.isActive ? kilograms.flatMap { kilograms in
                current.map { "\(kcal(Treadmill.perMinute($0, kilograms: kilograms) * 60)) an hour at this pace" }
            } : nil,
            distance: metres > 0 ? "\(units.distanceText(metres, digits: 1, locale: locale)) \(units.distanceName)" : nil,
            speed: mode == .stairs ? nil : current?.speed.map { Format.number(display(speed: $0, units: units), digits: 1, locale: locale) },
            speedUnit: speedUnit(units),
            grade: mode == .stairs ? nil : Format.number(current?.grade ?? 0, locale: locale),
            steps: mode == .stairs ? Format.number(current?.stepsPerMinute ?? 0, locale: locale) : nil,
            rails: mode == .walk ? current?.rails ?? false : nil,
            railsSub: mode == .walk ? (current?.rails == true
                ? "\(Format.number(Treadmill.railsCut(grade: current?.grade ?? 0) * 100, locale: locale))% less at this incline"
                : "Assumed hands off") : nil,
            parts: parts
        )
    }

    static func speedUnit(_ units: Units) -> String {
        units.distance == .km ? "km/h" : "mph"
    }

    /// m/s as km/h or mph.
    static func display(speed: Double, units: Units) -> Double {
        speed * 3_600 / units.distance.metres
    }

    /// The speed one step (0.1 km/h or mph) up or down, in m/s, kept in range.
    static func stepped(speed: Double, by steps: Int, units: Units) -> Double {
        let shown = ((display(speed: speed, units: units) * 10).rounded() + Double(steps)) / 10
        let range = Treadmill.speedRange
        return min(range.upperBound, max(range.lowerBound, shown * units.distance.metres / 3_600))
    }

    /// "3.0 mph · 5%", "3.0 mph · 5%, held the rails", "60 steps/min".
    static func setting(_ segment: TreadmillSession.Segment, units: Units, locale: Locale = .current) -> String {
        if segment.mode == .stairs { return "\(Format.number(segment.stepsPerMinute ?? 0, locale: locale)) steps/min" }
        let speed = Format.number(display(speed: segment.speed ?? 0, units: units), digits: 1, locale: locale)
        let text = "\(speed) \(speedUnit(units)) · \(Format.number(segment.grade ?? 0, locale: locale))%"
        return segment.holdsRails ? text + ", held the rails" : text
    }

    /// "22:00", "1:05:00".
    static func clock(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds))
        let hours = total / 3_600, minutes = total % 3_600 / 60, rest = total % 60
        return hours > 0 ? String(format: "%d:%02d:%02d", hours, minutes, rest) : String(format: "%d:%02d", minutes, rest)
    }
}
