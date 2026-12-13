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
        Entry(build: 68, lines: [
            "**Body fat** on Body: when a smart scale writes it to Apple Health, a line says which way it moved over the last 12 weeks. FlowState asks once to read it.",
        ]),
        Entry(build: 67, lines: [
            "**In a lift**, an exercise says when your last 3 sessions brought no new best, and the first set says why it offers one more rep.",
        ]),
        Entry(build: 66, lines: [
            "**Steps by hour** on Strain, with your busiest hour. In a lift with a rep range, the first set now offers **one more rep** than last time, and the next weight once every set reached the top.",
        ]),
        Entry(build: 65, lines: [
            "**Strain to aim for** on Today's plan, from your own usual Strain and Recovery's colour, with today's so far. In a lift session, **Log the sets left** logs the planned sets as shown at once.",
        ]),
        Entry(build: 64, lines: [
            "**Favorites:** swipe right on a food to star it, and it waits at the top of the add-food sheet. Typing only a number there, like “450 kcal”, offers a quick add.",
        ]),
        Entry(build: 63, lines: [
            "**Quick add** on the add-food sheet: calories, and protein, carbs and fat if you know them, without making a food first. Today now sets your goal against what you'll burn by midnight.",
        ]),
        Entry(build: 62, lines: [
            "**Heart alerts** on Recovery: when Apple Watch sends a high, low or irregular rhythm notification, a line under the score says so, on that day. Read from Apple Health; no score uses it. FlowState asks once to read them.",
        ]),
        Entry(build: 60, lines: [
            "**Earlier updates** brought water and mindful tags, the eating window on Food, How you felt on Trends, your mood on Today, night tags (the **Last night** card and the **Tags** page, with what came with a tag), crash notes, one-tap logging, Siri meals, automatic backups, Face ID, USDA foods, calories burned minute by minute, caffeine and more.",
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
