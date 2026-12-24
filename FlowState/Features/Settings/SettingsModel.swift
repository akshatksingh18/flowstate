import Foundation

/// What the Settings page says, computed without SwiftUI so tests pin the wording.
enum SettingsModel {
    static func recency(_ date: Day?, today: Day, calendar: Calendar = .current, locale: Locale = .current) -> String {
        guard let date else { return "No records available" }
        return Format.dayTitle(date, today: today, calendar: calendar, locale: locale)
    }

    static func intervention(backupFailed: Bool, signingDays: Int?) -> String? {
        if let signingDays, signingDays <= 1 { return "Check signing in App status" }
        return backupFailed ? "Check automatic backup" : nil
    }

    /// The week-start choices, Monday first.
    static let weekdays = [2, 3, 4, 5, 6, 7, 1]

    /// Sleep target choices: 6h to 10h in 15-minute steps, in minutes.
    static let sleepTargets = Array(stride(from: 360, through: 600, by: 15))

    /// "Monday" for 2.
    static func weekdayName(_ weekday: Int, calendar: Calendar = .current, locale: Locale = .current) -> String {
        var calendar = calendar
        calendar.locale = locale
        let symbols = calendar.weekdaySymbols
        return (1...symbols.count).contains(weekday) ? symbols[weekday - 1] : "—"
    }

    static func spread(_ spread: Preferences.BankSpread) -> (value: String, sub: String) {
        switch spread {
        case .even: ("Spread evenly", "What you save is shared over the days left")
        case .whole: ("All at once", "What you save is ready to use the next day")
        }
    }

    /// The calorie goal's number and its macro line, from today's goal.
    static func goal(_ targets: Nutrients?, units: Units = Units(), locale: Locale = .current) -> (value: String, unit: String?, sub: String) {
        guard let targets else { return ("Not set", nil, "Calories and macros, from today on") }
        let macros: [(String, Double?)] = [("Protein", targets.protein), ("carbs", targets.carbs), ("fat", targets.fat),
                                           ("fibre", targets.fiber)]
        let known = macros.compactMap { name, value in value.map { "\(name) \(Format.number($0, locale: locale))" } }
        let sub = known.isEmpty ? "No macro targets" : known.joined(separator: " · ") + " g"
        guard let energy = targets.energy else { return ("No calories", nil, sub) }
        return (units.energyText(energy, locale: locale), units.energyName, sub)
    }

    /// The food switch's line, from every field it writes (food's and water's), so a field added
    /// later shows here too: "Energy, protein, carbs, fat, fibre, caffeine, water".
    static func foodWrites(_ fields: [HealthField] = FoodEntry.healthFields + WaterDrink.healthFields) -> String {
        let words = fields.map { field in
            switch field {
            case .fiber: "fibre"
            case .bodyMass: "body mass"
            default: field.rawValue
            }
        }
        let line = words.joined(separator: ", ")
        return line.prefix(1).uppercased() + line.dropFirst()
    }

    static func weightUnit(_ unit: MassUnit?) -> String {
        unit?.rawValue ?? "As weighed"
    }

    /// The install's signing state from the profile's days left; nil means no profile.
    static func signing(daysLeft: Int?) -> (value: String, tone: Tone) {
        guard let daysLeft else { return ("Not signed", .muted) }
        let tone: Tone = daysLeft <= 1 ? .band(.red) : daysLeft <= 2 ? .band(.yellow) : .band(.green)
        return switch daysLeft {
        case ..<0: ("Expired", tone)
        case 0: ("Expires today", tone)
        case 1: ("1 day left", tone)
        default: ("\(daysLeft) days left", tone)
        }
    }

    static func signingSub(daysLeft: Int?) -> String {
        daysLeft == nil ? "Simulator or unsigned build" : "Renew with IPA Installer before it expires"
    }

    /// "Last one today at 8:41 · 24 MB".
    static func autoBackupSub(_ state: AutoBackupState?, now: Date = .now, calendar: Calendar = .current, locale: Locale = .current) -> String {
        guard let state else { return "Off. Pick a folder once, then nothing to remember." }
        if let failure = state.failure { return "Stopped. \(failure)" }
        guard let last = state.last else { return "Starts the next time you open FlowState" }
        let day = Format.dayTitle(Day(last, calendar: calendar), today: Day(now, calendar: calendar), calendar: calendar, locale: locale)
        let name = ["Today", "Yesterday"].contains(day) ? day.lowercased() : day
        var parts = ["Last one \(name) at \(Format.clock(last, calendar: calendar))"]
        if let bytes = state.bytes { parts.append(Int64(bytes).formatted(.byteCount(style: .file).locale(locale))) }
        return parts.joined(separator: " · ")
    }

    /// "To Files, with a password · last: Nov 29", or a hand-made one beside the automatic ones.
    static func exportSub(lastExport: Date?, automatic: Bool = false, calendar: Calendar = .current, locale: Locale = .current) -> String {
        if automatic { return "Make one by hand, any time" }
        let last = lastExport.map { Format.shortDate(Day($0, calendar: calendar), calendar: calendar, locale: locale) } ?? "never"
        return "To Files, with a password · last: \(last)"
    }

    /// Why the export passwords can't be used yet, or nil when they can.
    static func passwordProblem(_ password: String, confirm: String) -> String? {
        if password.count < BackupCrypto.minimumPassphraseLength {
            return "At least \(BackupCrypto.minimumPassphraseLength) characters."
        }
        return password == confirm ? nil : "The two passwords differ."
    }

    /// "Restored 120 days and 342 records from a backup made Nov 29."
    static func restored(_ summary: Backup.RestoreSummary, calendar: Calendar = .current, locale: Locale = .current) -> String {
        let made = Format.shortDate(Day(summary.createdAt, calendar: calendar), calendar: calendar, locale: locale)
        let days = summary.dailySummaries == 1 ? "1 day" : "\(summary.dailySummaries) days"
        let records = summary.records == 1 ? "1 record" : "\(summary.records) records"
        return "Restored \(days) and \(records) from a backup made \(made)."
    }
}
