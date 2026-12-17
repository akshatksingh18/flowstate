import Foundation

/// What each build changed, in plain words, for Today's note after an update: it shows once a build
/// with news replaces an older one, never on a first install, until dismissed. The app is
/// sideloaded, so nothing else says what an update brought.
enum WhatsNew {
    struct Entry: Equatable {
        /// The first build that had these changes.
        let build: Int
        /// One change each, in Markdown with the lead words in bold.
        let lines: [String]
    }

    /// The build whose news was last seen or dismissed.
    static let seenKey = "whatsNewSeenBuild"

    /// Newest first: a build with news adds its entry at the top.
    static let entries: [Entry] = [
        Entry(build: 82, lines: [
            "**Calorie bank** has its own card on Food: what you've banked since the week began, and **All today** to put all of it into one day. A goal under your resting burn is no longer raised to it.",
        ]),
        Entry(build: 81, lines: [
            "**A food's own units**: log in scoops, links or slices beside grams, and pick **What's left** to fill the day's calories. WHOOP's units come along on import.",
            "**Notifications** behind Today's bell, the last 90 days; **What stood out** on Recovery; a week strip and month on Food; and up to 2 rest days in any 7 keep a streak.",
        ]),
        Entry(build: 78, lines: [
            "**Foods from WHOOP** in Settings: pick WHOOP's database export and your saved foods join My foods with their calories and macros.",
        ]),
        Entry(build: 77, lines: [
            "**Starter splits** on the Split page: four ready-made plans with exercises, sets and rep ranges, among them Upper/Lower over 5 days. Adding one can also set your lift days.",
            "**Exercises** on Train: everything you've logged with its progress, a page each, and Merge into… for two names of one lift. Rest now counts on past zero until your next set.",
        ]),
        Entry(build: 74, lines: [
            "**Week plan** in Settings: pick lift and run days. Today says what the day holds, a missed day moves to the next free one, and runs can go to the Watch's Workout app.",
            "**Widgets** for the home and lock screens, and the rest timer on the lock screen, in the FlowState-widgets build: it keeps your data.",
        ]),
        Entry(build: 72, lines: [
            "**Earlier updates** brought what to eat today, blood pressure on Body, the weekend shift on Sleep, days at 7,000 steps on Trends, a warm-up ramp in a lift, keeping it off after a cut and body fat on Body, a note when a lift stalls, steps by hour on Strain, one more rep in a lift, Strain to aim for on Today's plan, favorites and quick add on the add-food sheet, heart alerts on Recovery, water and mindful tags, the eating window on Food, How you felt on Trends, your mood on Today, night tags (the **Last night** card and the **Tags** page, with what came with a tag), crash notes, one-tap logging, Siri meals, automatic backups, Face ID, USDA foods, calories burned minute by minute, caffeine and more.",
        ]),
    ]

    /// The lines of every entry after the build last seen, up to this one, newest first; none when
    /// nothing newer was seen.
    static func lines(current: Int, seen: Int, entries: [Entry] = entries) -> [String] {
        guard seen < current else { return [] }
        return entries.filter { $0.build > seen && $0.build <= current }.sorted { $0.build > $1.build }.flatMap(\.lines)
    }

    /// The build last seen, settled at launch before the first sync. With none stored, a phone that
    /// has synced before ran a build from before this note, so it counts as build 0 and sees every
    /// entry; one that hasn't is a first install, which counts as this build and sees nothing.
    static func seenAtLaunch(stored: Int?, current: Int, hasSynced: Bool) -> Int {
        stored ?? (hasSynced ? 0 : current)
    }

    static func recordLaunch(current: Int, hasSynced: Bool, defaults: UserDefaults = .standard) {
        let stored = defaults.object(forKey: seenKey) as? Int
        guard stored == nil else { return }
        defaults.set(seenAtLaunch(stored: stored, current: current, hasSynced: hasSynced), forKey: seenKey)
    }

    /// Today's lines now; none before the launch has settled the build last seen.
    static func pending(current: Int?, defaults: UserDefaults = .standard) -> [String] {
        guard let current, let seen = defaults.object(forKey: seenKey) as? Int else { return [] }
        return lines(current: current, seen: seen)
    }

    /// Dismissed or read: this build's news is seen.
    static func dismiss(current: Int?, defaults: UserDefaults = .standard) {
        guard let current else { return }
        defaults.set(current, forKey: seenKey)
    }
}
