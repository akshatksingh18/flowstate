import Foundation

/// What stood out in the last 30 nights, worked out again from the stored nights each time, as the
/// WHOOP app listed its findings: a vital outside your range three or more nights running, a night
/// with two or more outside, and Apple Watch's heart alerts. Newest first. Unusual for you, never a
/// sign of illness. Nothing new is stored. Pure.
enum StoodOut {
    struct Finding: Equatable {
        enum Kind: Equatable {
            case run, night, alert
        }

        let kind: Kind
        let title: String
        let first: Day
        let last: Day
    }

    /// One night's vitals and the day's heart alerts.
    struct Night {
        let day: Day
        let readings: [Vitals.Reading]
        let alerts: [HeartAlert]
    }

    static let days = 30
    /// Nights in a row outside the range, on the same side.
    static let runLength = 3
    /// Vitals outside on one night.
    static let nightCount = 2
    static let limit = 8

    /// The nights ending `day`, read from the history.
    static func make(history: ScoreHistory, through day: Day, calendar: Calendar = .current) -> [Finding] {
        let nights = (0..<days).reversed().map { offset -> Night in
            let night = day.adding(days: -offset, calendar: calendar)
            return Night(day: night, readings: Vitals.read(night, history: history), alerts: history[night]?.heartAlerts ?? [])
        }
        return findings(nights)
    }

    /// `nights` oldest first, one a day.
    static func findings(_ nights: [Night]) -> [Finding] {
        var found: [Finding] = []
        for kind in Vitals.Kind.allCases where kind.counts {
            var run: [Day] = []
            var side: Vitals.Side?
            func close() {
                if run.count >= runLength, let first = run.first, let last = run.last, let side {
                    found.append(Finding(kind: .run, title: "\(kind.rawValue) \(side == .above ? "above" : "below") your range, \(run.count) nights running",
                                         first: first, last: last))
                }
                run = []
                side = nil
            }
            for night in nights {
                let reading = night.readings.first { $0.kind == kind }
                guard let reading, reading.isOut, let now = reading.side else { close(); continue }
                if now != side { close() }
                side = now
                run.append(night.day)
            }
            close()
        }
        for night in nights {
            let out = Vitals.outside(night.readings)
            if out.count >= nightCount {
                found.append(Finding(kind: .night, title: "\(out.count) vitals outside your range: \(list(out.map { $0.kind == .hrv ? "HRV" : $0.kind.rawValue.lowercased() }))",
                                     first: night.day, last: night.day))
            }
            let kinds = HeartAlert.Kind.allCases.filter { kind in night.alerts.contains { $0.kind == kind } }
            for kind in kinds {
                let count = night.alerts.filter { $0.kind == kind }.count
                let name = HeartAlertWords.name(kind).lowercased()
                found.append(Finding(kind: .alert, title: "Apple Watch sent \(count == 1 ? "a" : "\(count)") \(name) alert\(count == 1 ? "" : "s")",
                                     first: night.day, last: night.day))
            }
        }
        return Array(found.enumerated().sorted { a, b in
            a.element.last != b.element.last ? a.element.last > b.element.last : a.offset < b.offset
        }.map(\.element).prefix(limit))
    }

    /// "Mon, Dec 14", or "Dec 12 to Dec 14".
    static func when(_ finding: Finding, today: Day, calendar: Calendar = .current, locale: Locale = .current) -> String {
        if finding.first == finding.last { return Format.dayTitle(finding.first, today: today, calendar: calendar, locale: locale) }
        return "\(Format.shortDate(finding.first, calendar: calendar, locale: locale)) to \(Format.shortDate(finding.last, calendar: calendar, locale: locale))"
    }

    static func symbol(_ kind: Finding.Kind) -> String {
        switch kind {
        case .run: "chart.line.uptrend.xyaxis"
        case .night: "moon.stars"
        case .alert: "heart.text.square"
        }
    }

    private static func list(_ names: [String]) -> String {
        guard names.count > 1, let last = names.last else { return names.first ?? "" }
        return names.dropLast().joined(separator: ", ") + " and " + last
    }
}
