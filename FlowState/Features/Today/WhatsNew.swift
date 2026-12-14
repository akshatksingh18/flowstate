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
        Entry(build: 75, lines: [
            "**Keep a session's changes** in your split: the finish summary lists a swap, extra sets, an added or skipped exercise, and one button keeps the ones switched on, with Undo.",
            "**A note for a workout**, written at the top of a session, shows there each time and on Train before you start.",
            "**Sets per muscle over 12 weeks** on Train, beside this week, with the fewest named and no target.",
        ]),
        Entry(build: 74, lines: [
            "**Week plan** in Settings: pick lift and run days. Today says what the day holds, a missed day moves to the next free one, and runs can go to the Watch's Workout app.",
            "**Widgets** for the home and lock screens, and the rest timer on the lock screen, in the FlowState-widgets build: it keeps your data.",
        ]),
        Entry(build: 73, lines: [
            "**What to eat today** for your cut or bulk, on Today's Food: the day's burn by midnight less your goal's rate.",
            "**Blood pressure** on Body: a cuff's readings in Apple Health, averaged over 4 weeks. Health asks once to read it.",
        ]),
        Entry(build: 72, lines: [
            "**Weekend shift** on Sleep: how much later the middle of your sleep sits on weekend nights than on weeknights.",
        ]),
        Entry(build: 71, lines: [
            "**Steps** on Trends: how many days reached 7,000, past which a 2025 review of 57 studies found the risk of death fell little.",
        ]),
        Entry(build: 70, lines: [
            "**Warm-ups** in a lift: the first time you warm up an exercise, it offers 6 reps at 40%, then 80% of today's load.",
        ]),
        Entry(build: 67, lines: [
            "**Earlier updates** brought keeping it off after a cut and body fat on Body, a note when a lift stalls, steps by hour on Strain, one more rep in a lift, Strain to aim for on Today's plan, favorites and quick add on the add-food sheet, heart alerts on Recovery, water and mindful tags, the eating window on Food, How you felt on Trends, your mood on Today, night tags (the **Last night** card and the **Tags** page, with what came with a tag), crash notes, one-tap logging, Siri meals, automatic backups, Face ID, USDA foods, calories burned minute by minute, caffeine and more.",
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
