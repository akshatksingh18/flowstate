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
        Entry(build: 100, lines: [
            "**Widgets** for the home and lock screens now come with every update: touch and hold the screen, then add FlowState. In a lift session, the lock screen counts down your rest.",
        ]),
        Entry(build: 99, lines: [
            "**Train:** log left and right on their own for one arm or leg at a time. Say which plates, dumbbells and machines you have in Settings, Units and shortcuts, and suggested weights keep to them. When a lift stops improving, one tap swaps it, goes lighter or tries more reps.",
        ]),
        Entry(build: 97, lines: [
            "**A colourful new look:** each area has its own colour, with bold headings and an app icon.",
            "**Train:** tap a finished session to correct or re-date it, or log a past one. Time planks, hangs and carries in seconds. A body picture shows the muscles you trained this week.",
        ]),
        Entry(build: 96, lines: [
            "**Tidied after trying every button on the iPhone:** rows and buttons take a tap anywhere, typed changes ask before they're thrown away, measurements and goals can be corrected or removed, and a finished session closes by itself.",
        ]),
        Entry(build: 94, lines: [
            "**Food** remembers portions by meal. **Train** learns routine times and swaps. Set up **My support plan** in Pause or export health trends from Settings → Backup and transfer.",
        ]),
        Entry(build: 93, lines: [
            "**Pause** on Today or Food for a moment of support. Try **Gentle mode** for meal notes, find **My notes** in Trends or set a finish time in Edit workout.",
        ]),
        Entry(build: 85, lines: [
            "**Today** now follows your day. Choose your focus and **Quiet mode** in Settings. Use **Log** on any tab, adjust a session on **Train**, preview your **Food** budget or replay a day in **Trends**.",
        ]),
        Entry(build: 77, lines: [
            "**Train** has four starter splits, exercise history and name merging. Rest counts past zero until your next set. **Week plan** in Settings: pick lift and run days. Today says what the day holds, a missed day moves to the next free one, and runs can go to the Watch's Workout app. **Widgets** for the home and lock screens, and the rest timer on the lock screen, in the FlowState-widgets build: it keeps your data. **Food** has a calorie bank card, your own units, WHOOP imports and a calendar. Earlier updates added quick food logging, sleep and heart insights, night tags, mood, backups and Face ID.",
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
