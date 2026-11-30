import Foundation

/// How numbers, durations and times read on screen. Pure, so tests pin the wording.
enum Format {
    static let minus = "\u{2212}"

    /// "7h 43m".
    static func hoursMinutes(_ seconds: Double) -> String {
        let minutes = max(0, Int((seconds / 60).rounded()))
        return "\(minutes / 60)h \(String(format: "%02d", minutes % 60))m"
    }

    /// "+33m", "−12m", "+1h 05m".
    static func signedDuration(_ seconds: Double) -> String {
        let minutes = Int((abs(seconds) / 60).rounded())
        let sign = minutes == 0 ? "" : seconds < 0 ? minus : "+"
        return minutes >= 60 ? sign + hoursMinutes(Double(minutes) * 60) : "\(sign)\(minutes)m"
    }

    /// Grouped, with `digits` decimals: "2,300", "11.6".
    static func number(_ value: Double, digits: Int = 0, locale: Locale = .current) -> String {
        value.formatted(.number.precision(.fractionLength(digits)).locale(locale))
    }

    /// A signed number with the true minus sign: "+0.3", "−2", and "0" when it rounds to zero.
    static func signed(_ value: Double, digits: Int = 0, locale: Locale = .current) -> String {
        let text = number(abs(value), digits: digits, locale: locale)
        let rounded = (abs(value) * pow(10, Double(digits))).rounded()
        return rounded == 0 ? text : (value < 0 ? minus : "+") + text
    }

    /// "23:42", 24-hour.
    static func clock(_ date: Date, calendar: Calendar = .current) -> String {
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        return String(format: "%02d:%02d", parts.hour ?? 0, parts.minute ?? 0)
    }

    /// "23:18" from minutes after noon (the Sleep score's bedtime scale).
    static func clock(minutesAfterNoon minutes: Double) -> String {
        let total = ((Int(minutes.rounded()) + 720) % 1440 + 1440) % 1440
        return String(format: "%02d:%02d", total / 60, total % 60)
    }

    /// "28:40", or "1:02:05" from an hour.
    static func elapsed(_ seconds: Double) -> String {
        let total = max(0, Int(seconds.rounded()))
        let hours = total / 3600
        if hours > 0 { return String(format: "%d:%02d:%02d", hours, (total % 3600) / 60, total % 60) }
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    /// Minutes and seconds per km: "5:31".
    static func pace(seconds: Double, metres: Double) -> String? {
        guard metres > 0, seconds > 0 else { return nil }
        let perKilometre = Int((seconds / (metres / 1000)).rounded())
        return String(format: "%d:%02d", perKilometre / 60, perKilometre % 60)
    }

    /// "Nov 29".
    static func shortDate(_ day: Day, calendar: Calendar = .current, locale: Locale = .current) -> String {
        let style = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone).month(.abbreviated).day()
        return day.start(calendar: calendar).formatted(style)
    }

    /// "Mon", or "Monday" when `wide`.
    static func weekday(_ day: Day, wide: Bool = false, calendar: Calendar = .current, locale: Locale = .current) -> String {
        let style = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone).weekday(wide ? .wide : .abbreviated)
        return day.start(calendar: calendar).formatted(style)
    }

    /// "1st", "2nd", "3rd", "11th".
    static func ordinal(_ value: Int) -> String {
        let teen = (11...13).contains(value % 100)
        let suffix = teen ? "th" : [1: "st", 2: "nd", 3: "rd"][value % 10] ?? "th"
        return "\(value)\(suffix)"
    }

    /// The workout's name from its `HKWorkoutActivityType` raw value.
    static func activity(_ raw: UInt) -> String {
        switch raw {
        case 13: "Cycling"
        case 16: "Elliptical"
        case 20, 50: "Strength"
        case 24: "Hike"
        case 35: "Rowing"
        case 37: "Run"
        case 46: "Swim"
        case 52: "Walk"
        case 57: "Yoga"
        case 63: "HIIT"
        default: "Workout"
        }
    }
}
