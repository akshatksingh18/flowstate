import Foundation

/// The widgets' short words, kept beside the snapshot so the app's tests cover them.
enum TodayWidgetText {
    /// "R 64 · S 9.8 · Sl 82", with "—" for a score still waiting.
    static func scores(_ snapshot: WidgetSnapshot) -> String {
        let short = ["Recovery": "R", "Strain": "S", "Sleep": "Sl"]
        return snapshot.scores.map { "\(short[$0.name] ?? $0.name) \($0.isReady ? $0.text : "—")" }.joined(separator: " · ")
    }

    /// "Lift day: Push A" from "Lift day: Push A · 1 of 3 done this week", which the lock screen would cut off.
    static func shortPlan(_ line: String) -> String {
        line.components(separatedBy: " · ").first ?? line
    }

    /// "Recovery 64 · 640 kcal left"
    static func inline(_ snapshot: WidgetSnapshot) -> String {
        let recovery = snapshot.score("Recovery").map { "Recovery \($0.isReady ? $0.text : "—")" }
        return [recovery, snapshot.food].compactMap { $0 }.joined(separator: " · ")
    }
}
