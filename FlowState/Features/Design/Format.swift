import Foundation

/// How numbers, durations and times read on screen. Pure, so tests pin the wording.
enum Format {
    static let minus = "\u{2212}"

    /// "7h 43m".
    static func hoursMinutes(_ seconds: Double) -> String {
        let minutes = max(0, Int((seconds / 60).rounded()))
        return "\(minutes / 60)h \(String(format: "%02d", minutes % 60))m"
    }

    /// "8h", "1h 12m", "30m": hours and minutes, leaving out a zero part.
    static func shortDuration(_ seconds: Double) -> String {
        let minutes = max(0, Int((seconds / 60).rounded()))
        if minutes < 60 { return "\(minutes)m" }
        return minutes % 60 == 0 ? "\(minutes / 60)h" : hoursMinutes(seconds)
    }

    /// "40 min", or "1h 10m" from an hour.
    static func duration(_ seconds: Double) -> String {
        let minutes = max(0, Int((seconds / 60).rounded()))
        return minutes < 60 ? "\(minutes) min" : hoursMinutes(seconds)
    }

    /// "+33m", "−12m", "+1h 05m".
    static func signedDuration(_ seconds: Double) -> String {
        let minutes = Int((abs(seconds) / 60).rounded())
        let sign = minutes == 0 ? "" : seconds < 0 ? minus : "+"
        return minutes >= 60 ? sign + hoursMinutes(Double(minutes) * 60) : "\(sign)\(minutes)m"
    }

    /// Grouped, with `digits` decimals: "2,300", "11.6"; a value that rounds to zero reads "0", never "-0".
    static func number(_ value: Double, digits: Int = 0, locale: Locale = .current) -> String {
        let shown = (abs(value) * pow(10, Double(digits))).rounded() == 0 ? 0 : value
        return shown.formatted(.number.precision(.fractionLength(digits)).locale(locale))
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

    /// Minutes and seconds per the distance unit: "5:31".
    static func pace(seconds: Double, metres: Double, units: Units = Units()) -> String? {
        guard metres > 0, seconds > 0 else { return nil }
        let perUnit = Int((seconds / (metres / units.distance.metres)).rounded())
        return String(format: "%d:%02d", perUnit / 60, perUnit % 60)
    }

    /// "Nov 29".
    static func shortDate(_ day: Day, calendar: Calendar = .current, locale: Locale = .current) -> String {
        let style = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone).month(.abbreviated).day()
        return day.start(calendar: calendar).formatted(style)
    }

    /// "Nov 25 – Dec 24", with each year when they differ: "Dec 25, 2025 – Dec 24, 2026".
    static func dateRange(_ first: Day, _ last: Day, calendar: Calendar = .current, locale: Locale = .current) -> String {
        let plain = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone).month(.abbreviated).day()
        let style = first.year == last.year ? plain : plain.year()
        return [first, last].map { $0.start(calendar: calendar).formatted(style) }.joined(separator: " – ")
    }

    /// "Mon", or "Monday" when `wide`.
    static func weekday(_ day: Day, wide: Bool = false, calendar: Calendar = .current, locale: Locale = .current) -> String {
        let style = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone).weekday(wide ? .wide : .abbreviated)
        return day.start(calendar: calendar).formatted(style)
    }

    /// "Today", "Yesterday", or "Sat, Nov 28".
    static func dayTitle(_ day: Day, today: Day, calendar: Calendar = .current, locale: Locale = .current) -> String {
        if day == today { return "Today" }
        if day == today.adding(days: -1, calendar: calendar) { return "Yesterday" }
        return "\(weekday(day, calendar: calendar, locale: locale)), \(shortDate(day, calendar: calendar, locale: locale))"
    }

    /// "Today at 18:22", "Wed, Dec 16 at 09:05"; another year is named.
    static func stamp(_ date: Date, now: Date = .now, calendar: Calendar = .current, locale: Locale = .current) -> String {
        let day = Day(date, calendar: calendar)
        let year = calendar.component(.year, from: date)
        let named = year == calendar.component(.year, from: now) ? "" : ", \(year)"
        return "\(dayTitle(day, today: Day(now, calendar: calendar), calendar: calendar, locale: locale))\(named) at \(clock(date, calendar: calendar))"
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
        case 44: "Stair climber"
        case 46: "Swim"
        case 52: "Walk"
        case 57: "Yoga"
        case 63: "HIIT"
        default: "Workout"
        }
    }

    /// The workout's SF Symbol, from the same raw value.
    static func activitySymbol(_ raw: UInt) -> String {
        switch raw {
        case 13: "figure.outdoor.cycle"
        case 16: "figure.elliptical"
        case 20, 50: "dumbbell.fill"
        case 24: "figure.hiking"
        case 35: "figure.rower"
        case 37: "figure.run"
        case 44: "figure.stair.stepper"
        case 46: "figure.pool.swim"
        case 52: "figure.walk"
        case 57: "figure.yoga"
        case 63: "figure.highintensity.intervaltraining"
        default: "figure.mixed.cardio"
        }
    }
}

/// Stored metres and kcal as the chosen units read: the number alone, with the unit's name beside.
extension Units {
    var distanceName: String { distance.rawValue }
    var energyName: String { energy.rawValue }

    /// "2,300" from kcal.
    func energyText(_ kilocalories: Double, locale: Locale = .current) -> String {
        Format.number(energy.value(fromKilocalories: kilocalories), locale: locale)
    }

    /// "+750" from kcal.
    func signedEnergy(_ kilocalories: Double, locale: Locale = .current) -> String {
        Format.signed(energy.value(fromKilocalories: kilocalories), locale: locale)
    }

    /// "5.02" from metres.
    func distanceText(_ metres: Double, digits: Int, locale: Locale = .current) -> String {
        Format.number(metres / distance.metres, digits: digits, locale: locale)
    }

    /// Body weight's rough energy: 7,700 kcal per kg.
    var energyPerKilogram: String { energy == .kcal ? "7,700 kcal per kg" : "32,200 kJ per kg" }

    /// Protein, carbs and fat's energy per gram.
    var energyPerGram: String { energy == .kcal ? "4, 4 and 9 kcal per gram" : "16.7, 16.7 and 37.7 kJ per gram" }
}
