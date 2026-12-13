import Foundation

/// What Today hands the widgets: the three scores, food left and the week plan's lines, already in
/// words, for the day they describe. Written by the app, read by the widget extension. Foundation only.
struct WidgetSnapshot: Codable, Equatable {
    struct Score: Codable, Equatable {
        /// "Recovery"
        let name: String
        /// "64", "9.8" or "—"
        let text: String
        /// How full the score is, 0–1.
        let fraction: Double
        let isReady: Bool
    }

    /// The start of the day it describes.
    let day: Date
    let written: Date
    let scores: [Score]
    /// "640 kcal and 52 g protein left"; nil without a goal.
    var food: String? = nil
    var plan: [String] = []

    /// Whether it still describes `now`'s day.
    func isCurrent(at now: Date, calendar: Calendar = .current) -> Bool {
        calendar.isDate(day, inSameDayAs: now)
    }

    func score(_ name: String) -> Score? { scores.first { $0.name == name } }

    /// The demo the widget gallery shows before the app has written anything.
    static func placeholder(now: Date = .now, calendar: Calendar = .current) -> WidgetSnapshot {
        WidgetSnapshot(day: calendar.startOfDay(for: now), written: now,
                       scores: [Score(name: "Recovery", text: "64", fraction: 0.64, isReady: true),
                                Score(name: "Strain", text: "9.8", fraction: 0.47, isReady: true),
                                Score(name: "Sleep", text: "82", fraction: 0.82, isReady: true)],
                       food: "640 kcal left", plan: ["Lift day: Push A"])
    }
}
