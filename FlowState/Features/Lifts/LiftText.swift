import Foundation

/// How the lift screens word loads, sets, rest and dates. Pure, so tests pin the wording.
enum LiftText {
    static func mode(_ mode: LoadMode) -> String {
        switch mode {
        case .platesPerSide: "Plates per side"
        case .perHand: "Per hand"
        case .stack: "Stack"
        case .weightLoaded: "Plate-loaded"
        case .addedWeight: "Added weight"
        case .total: "Total"
        }
    }

    /// What the number means, for the load menu.
    static func modeHint(_ mode: LoadMode) -> String {
        switch mode {
        case .platesPerSide: "Barbell, bar not counted"
        case .perHand: "One dumbbell or kettlebell"
        case .stack: "The machine's pin"
        case .weightLoaded: "Plates on a machine"
        case .addedWeight: "On top of bodyweight"
        case .total: "Everything, bar included"
        }
    }

    /// "77.5", "80", "1.25": up to two decimals, no grouping.
    static func load(_ value: Double, locale: Locale = .current) -> String {
        value.formatted(.number.precision(.fractionLength(0...2)).grouping(.never).locale(locale))
    }

    /// "77.5 × 8"; a bodyweight set of an added-weight exercise is "BW × 12".
    static func set(load: Double, reps: Int, mode: LoadMode, locale: Locale = .current) -> String {
        let weight = mode == .addedWeight && load == 0 ? "BW" : self.load(load, locale: locale)
        return "\(weight) × \(reps)"
    }

    static func set(_ set: LiftSet, mode: LoadMode, locale: Locale = .current) -> String {
        self.set(load: set.load, reps: set.reps, mode: mode, locale: locale)
    }

    /// "Each side: 45 + 10", with the bar named when the load counts it; nil when the load isn't a
    /// barbell's.
    static func plates(load: Double, mode: LoadMode, unit: LoadUnit, locale: Locale = .current) -> String? {
        guard let side = LiftPlates.side(load: load, mode: mode, unit: unit) else { return nil }
        let weight = "\(self.load(LiftPlates.bar(unit), locale: locale)) \(unit.rawValue)"
        let bar = mode == .total ? " (\(weight) bar)" : ""
        let (stacks, left) = LiftPlates.plates(side, unit: unit)
        let over = left > 0 ? "\(self.load(left, locale: locale)) \(unit.rawValue) that no plate makes" : nil
        guard !stacks.isEmpty else {
            return over.map { "Each side: \($0)\(bar)" } ?? (mode == .total ? "Just the bar, \(weight)" : "Just the bar")
        }
        let plates = stacks.map { $0.count == 1 ? self.load($0.size, locale: locale) : "\($0.count) × \(self.load($0.size, locale: locale))" }
            .joined(separator: " + ")
        return "Each side: \(plates)\(over.map { ", and \($0)" } ?? "")\(bar)"
    }

    /// The running session on the tab bar: "Push day · rest 1:24", or its minutes between rests.
    static func running(_ session: LiftWorkout, restLeft: TimeInterval, now: Date) -> String {
        let name = session.splitName ?? "Lift session"
        return restLeft > 0 ? "\(name) · rest \(rest(Int(restLeft.rounded(.up))))" : "\(name) · \(minutes(from: session.startedAt, to: now)) min"
    }

    /// "2:30".
    static func rest(_ seconds: Int) -> String {
        let total = max(0, seconds)
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    /// "today", "yesterday", the weekday within the last week, else the date.
    static func when(_ date: Date, now: Date, calendar: Calendar = .current, locale: Locale = .current) -> String {
        let day = Day(date, calendar: calendar)
        let today = Day(now, calendar: calendar)
        let days = calendar.dateComponents([.day], from: day.start(calendar: calendar), to: today.start(calendar: calendar)).day ?? 0
        switch days {
        case 0: return "today"
        case 1: return "yesterday"
        case 2...6: return Format.weekday(day, wide: true, calendar: calendar, locale: locale)
        default: return Format.shortDate(day, calendar: calendar, locale: locale)
        }
    }

    /// "Plates per side · 3 sets · rest 2:30", with the setup when there is one.
    static func detail(_ exercise: LiftSplit.Exercise) -> String {
        var parts = [mode(exercise.loadMode)]
        if !exercise.equipmentNote.isEmpty { parts.append(exercise.equipmentNote) }
        parts.append(exercise.sets == 1 ? "1 set" : "\(exercise.sets) sets")
        parts.append("rest \(rest(exercise.rest))")
        return parts.joined(separator: " · ")
    }

    /// Whole minutes of a session, at least 1.
    static func minutes(from start: Date, to end: Date) -> Int {
        max(1, Int((end.timeIntervalSince(start) / 60).rounded()))
    }

    static func count(_ value: Int, _ one: String, _ many: String) -> String {
        "\(value) \(value == 1 ? one : many)"
    }
}
