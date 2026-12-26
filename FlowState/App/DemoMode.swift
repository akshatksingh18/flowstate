import Foundation
import SwiftUI

/// A launch mode for simulator screenshots in CI. Launched with `-FlowStateDemo YES`, a Debug
/// build opens an in-memory store seeded with synthetic days, food, weigh-ins, tape sessions and
/// lifts, and never touches HealthKit; `-FlowStateTab trends` picks the first tab,
/// `-FlowStateTrain lifts` the Train page, `-FlowStatePage run` a pushed page or sheet, `-FlowStateHour 8` Today's hour,
/// `-FlowStateScroll end` (or points, or a marker such as `burned`) how far down, and `-FlowStateEmpty YES` opens with no data,
/// as on a first launch. Release builds ignore them all, so the installed app has no demo path.
enum DemoMode {
    static var isOn: Bool {
        #if DEBUG
        return UserDefaults.standard.bool(forKey: "FlowStateDemo")
        #else
        return false
        #endif
    }

    /// The tab named by `-FlowStateTab`, in any case.
    static var tab: AppTab? {
        guard isOn, let name = UserDefaults.standard.string(forKey: "FlowStateTab")?.lowercased() else { return nil }
        return AppTab.allCases.first { $0.rawValue.lowercased() == name }
    }

    /// Whether `-FlowStateTrain lifts` asks Train to open on Lifts.
    static var opensLifts: Bool {
        isOn && UserDefaults.standard.string(forKey: "FlowStateTrain")?.lowercased() == "lifts"
    }

    /// Whether the demo opens on a running session, full screen, as starting one does.
    static var opensSession: Bool {
        opensLifts && ["session", "session-later", "session-typing", "session-swap", "session-hold", "session-sides", "session-stalled", "treadmill"].contains(page ?? "")
    }

    /// Whether `-FlowStateEmpty YES` asks for a store with nothing in it.
    static var isEmpty: Bool {
        isOn && UserDefaults.standard.bool(forKey: "FlowStateEmpty")
    }

    /// The page named by `-FlowStatePage`: settings, week (Today's streaks), month (the day picker),
    /// past (Today two days back), recovery, strain, sleep, run, split, weigh-ins,
    /// how (a tab page's explanation), check-in-how (Food's weekly check-in explained), waist-how
    /// (Body's waist to height explained), session-swap (a lift session's swap sheet),
    /// add-breakfast (the food sheet), add-two (with two foods just added), add-portion, add-empty-portion,
    /// add-label (serving-based food editor), session (a lift session
    /// under way) or session-typing (with its load field open) or session-hold (a plank to time) or
    /// session-sides (a single-leg exercise) or session-stalled (one with no new best lately), edit-session (a finished session
    /// to correct) or past-session (one to log), lift-summary (a session's finish
    /// summary), treadmill (a treadmill session under way) or treadmill-done (today's, finished),
    /// cut (weight falling too fast) or cut-how (with what that means), reminder (Today's note) or
    /// reminder-sheet (what it opens), muscles (a lift session done today), reminder-stopped (automatic backup's note), backup (its setup)
    /// or backup-password (the second step), copy-day (an earlier day to copy),
    /// add-sentence (a meal typed into the food sheet) or add-question (with a word it doesn't know),
    /// add-usda (a search with USDA's foods),
    /// recipe (a dish's recipe) or portion (its portions), siri-food (a spoken meal's card),
    /// siri-card (the usual meal's card), usual.breakfast, weight or scan (as the icon's long press opens them),
    /// way-back (Today after a break from logging), lock (the Face ID cover), spreadsheet (Settings' export)
    /// meal-fill (the usual breakfast to fill in), tags (Trends' Tags page), problems (Settings' problem
    /// reports), problem-note (Today's note after a crash), whats-new (Today's row after an update) or
    /// whats-new-sheet (what it opens). Expanded rows use score-details, night-tags, energy-details,
    /// watch-readings, weekly-change, nutrition, training-insights or workout-history. Settings
    /// uses the units, plates, privacy and backup scroll markers to open the corresponding panel.
    static var page: String? {
        isOn ? UserDefaults.standard.string(forKey: "FlowStatePage")?.lowercased() : nil
    }

    /// Automatic backup as the page "settings" shows it: on, the last one at 8:41 today.
    static var autoBackup: AutoBackupState? {
        guard ["settings", "reminder-stopped"].contains(page) else { return nil }
        let last = Calendar.current.date(bySettingHour: 8, minute: 41, second: 0, of: .now)
        return AutoBackupState(place: "iCloud Drive", bookmark: Data(), last: last, bytes: 24_100_000, mark: nil,
                               failure: page == "reminder-stopped" ? AutoBackupFolder.Failure.gone.localizedDescription : nil)
    }

    /// The moment Today's words are made for: now, or today at `-FlowStateHour`.
    static var now: Date {
        guard isOn, let value = UserDefaults.standard.string(forKey: "FlowStateHour"), let hour = Int(value) else { return .now }
        return Calendar.current.date(bySettingHour: hour, minute: 0, second: 0, of: .now) ?? .now
    }

    /// The preferences the demo opens with: the defaults with a week plan (lifts Mon, Wed, Fri; runs
    /// Tue, Sat), in miles and kJ with `-FlowStateUnits mi-kJ`.
    static var preferences: Preferences {
        var preferences = UserDefaults.standard.string(forKey: "FlowStateUnits")?.lowercased() == "mi-kj"
            ? Preferences(distanceUnit: .mi, energyUnit: .kJ) : Preferences()
        preferences.liftDays = [2, 4, 6]
        preferences.runDays = [3, 7]
        if page == "gentle" { preferences.gentleMode = true }
        return preferences
    }

    enum Scroll: Equatable { case end, points(Double), marker(String) }

    /// How far `-FlowStateScroll` asks pages to scroll: "end", points from the top, or the name of
    /// a marker the page puts on a panel ("burned" on Food).
    static var scroll: Scroll? {
        guard isOn, let value = UserDefaults.standard.string(forKey: "FlowStateScroll")?.lowercased() else { return nil }
        return parseScroll(value)
    }

    static func parseScroll(_ value: String) -> Scroll {
        if value == "end" { return .end }
        return Double(value).map(Scroll.points) ?? .marker(value)
    }

    /// Scrolls a page to the marker `-FlowStateScroll` names, if it names one, and again once
    /// anything that loaded late has drawn.
    @MainActor static func scrollToMarker(_ proxy: ScrollViewProxy) async {
        guard case .marker(let name) = scroll else { return }
        DemoReady.shared.begin()
        defer { DemoReady.shared.end() }
        for _ in 0..<3 {
            try? await Task.sleep(for: .seconds(1))
            if Task.isCancelled { return }
            proxy.scrollTo(name, anchor: .top)
        }
    }

    /// The marker Lifts puts after its last row: a list scrolls to a row, not a position.
    static let end = "demo-end"

    /// Scrolls to the marker, and again once anything that loaded late has drawn.
    @MainActor static func scrollToEnd(_ proxy: ScrollViewProxy) async {
        DemoReady.shared.begin()
        defer { DemoReady.shared.end() }
        proxy.scrollTo(end, anchor: .bottom)
        try? await Task.sleep(for: .seconds(1))
        proxy.scrollTo(end, anchor: .bottom)
    }

    static let profile = Profile(birthday: Day(year: 1994, month: 6, day: 12), sex: .male, heightCentimeters: 178)
}
