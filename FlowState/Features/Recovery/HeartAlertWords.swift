import Foundation

/// What Recovery says about Apple Watch's heart notifications: that the Watch sent one, when, and
/// the bpm setting it carries. Facts only, never what an alert means. Pure.
enum HeartAlertWords {
    /// Today's line in Recovery's card.
    struct Line: Equatable {
        /// "Apple Watch sent a high heart rate alert at 14:05"; "Apple Watch sent 2 heart alerts"
        let title: String
        /// "Above 120 bpm, your setting"; "Low heart rate 03:40 · irregular rhythm 04:12"; nil for one
        /// irregular rhythm alert, which has no setting.
        let sub: String?
    }

    /// One row of the sheet.
    struct Row: Equatable {
        /// "High heart rate"
        let label: String
        /// "14:05 · above 120 bpm, your setting"; "23:40 the evening before"
        let sub: String
    }

    /// One paragraph of the sheet.
    struct Part: Equatable {
        let title: String
        let text: String
    }

    static let pageTitle = "Heart alerts"
    static let source = "from Apple Watch"
    static let none = "None this day."
    /// The sheet's paragraphs: what this is, where Apple explains each one, what no alert means.
    static let about: [Part] = [
        Part(title: "What this is", text: "Apple Watch sends these notifications when you've turned them on. FlowState reads them from Apple Health and shows them on the day they came. It doesn't check your heart itself, and no score uses them."),
        Part(title: "What each one means", text: "Apple explains each one in the Health app, under Browse, Heart."),
        Part(title: "No alert", text: "No alert doesn't mean the Watch checked all day: it checks only while these notifications are on, irregular rhythm only now and then, and none in Low Power Mode."),
    ]
    static let openHealth = "Open Health"
    static let healthFailed = "The Health app didn't open. Open it from the Home Screen, then Browse, Heart."

    static func name(_ kind: HeartAlert.Kind) -> String {
        switch kind {
        case .high: "High heart rate"
        case .low: "Low heart rate"
        case .irregular: "Irregular rhythm"
        }
    }

    /// "Above 120 bpm, your setting"; nil without a setting.
    static func setting(_ alert: HeartAlert) -> String? {
        guard let threshold = alert.threshold, alert.kind != .irregular else { return nil }
        return "\(alert.kind == .high ? "Above" : "Below") \(Format.number(threshold)) bpm, your setting"
    }

    /// "14:05", or "23:40 the evening before" for an alert in the night before the day began.
    static func time(_ alert: HeartAlert, day: Day, calendar: Calendar = .current) -> String {
        let clock = Format.clock(alert.time, calendar: calendar)
        return alert.time < day.start(calendar: calendar) ? "\(clock) the evening before" : clock
    }

    /// Recovery's card line on Today; nil on a day without an alert.
    static func line(_ alerts: [HeartAlert]?, day: Day, calendar: Calendar = .current) -> Line? {
        guard let alerts, let first = alerts.first else { return nil }
        if alerts.count == 1 {
            let article = first.kind == .irregular ? "an" : "a"
            return Line(title: "Apple Watch sent \(article) \(name(first.kind).lowercased()) alert at \(time(first, day: day, calendar: calendar))",
                        sub: setting(first))
        }
        let list = alerts.map { "\(name($0.kind)) \(time($0, day: day, calendar: calendar))" }.joined(separator: " · ")
        return Line(title: "Apple Watch sent \(alerts.count) heart alerts", sub: sentenceCase(list))
    }

    /// The line under Recovery's score on its page: "Apple Watch: low heart rate alert 03:40,
    /// irregular rhythm alert 04:12"; nil on a day without one.
    static func pageLine(_ alerts: [HeartAlert]?, day: Day, calendar: Calendar = .current) -> String? {
        guard let alerts, !alerts.isEmpty else { return nil }
        let list = alerts.map { "\(name($0.kind).lowercased()) alert \(time($0, day: day, calendar: calendar))" }.joined(separator: ", ")
        return "Apple Watch: \(list)"
    }

    static func rows(_ alerts: [HeartAlert], day: Day, calendar: Calendar = .current) -> [Row] {
        alerts.map { alert in
            Row(label: name(alert.kind),
                sub: [time(alert, day: day, calendar: calendar), setting(alert).map(sentenceCaseLower)].compactMap { $0 }.joined(separator: " · "))
        }
    }

    /// "Low heart rate 03:40 · irregular rhythm 04:12": only the first word keeps its capital.
    private static func sentenceCase(_ text: String) -> String {
        guard let first = text.first else { return text }
        return first.uppercased() + text.dropFirst().lowercased()
    }

    private static func sentenceCaseLower(_ text: String) -> String {
        guard let first = text.first else { return text }
        return first.lowercased() + text.dropFirst()
    }
}
