import Foundation

/// Today's Last night card: the tags worked out from what you logged, and the ones to tap, for the
/// night that ended on `day`. Pure.
struct LastNightTags: Equatable {
    /// Today's card shows until this hour, and only while nothing is tapped when Today opens.
    static let untilHour = 12

    struct Auto: Equatable {
        let name: String
        /// "15:20 · 95 mg", "21:40", "21:05 · unpleasant", "14 min"; nil for Ill.
        let detail: String?
        let isDropped: Bool
    }

    struct Chip: Equatable {
        let name: String
        let isOn: Bool
        /// One of yours, which can be taken off the card.
        let isOwn: Bool
    }

    let day: Day
    let autos: [Auto]
    let chips: [Chip]
    /// Drinks, while Alcohol is on.
    let drinks: Int?

    var isTapped: Bool { chips.contains(where: \.isOn) }

    static func make(day: Day, logs: TagLogs, history: ScoreHistory, own: [String]) -> LastNightTags {
        let record = logs.tags[day]
        let dropped = Set(record?.dropped ?? [])
        let autos = logs.onNight(day, history: history).found.map {
            Auto(name: $0.name, detail: detail($0, calendar: history.calendar), isDropped: dropped.contains($0.name))
        }
        let tapped = record?.tapped ?? []
        // A tapped tag no longer on the card (one of yours taken off) still shows, so it can be untapped.
        let names = TagName.offered + own + tapped.filter { !TagName.offered.contains($0) && !own.contains($0) }
        return LastNightTags(day: day, autos: autos,
                             chips: names.map { Chip(name: $0, isOn: tapped.contains($0), isOwn: own.contains($0)) },
                             drinks: tapped.contains(TagName.alcohol) ? record?.drinks : nil)
    }

    static func detail(_ found: AutoTags.Found, calendar: Calendar) -> String? {
        if let minutes = found.minutes { return "\(Format.number(minutes))\u{00A0}min" }
        guard let time = found.time else { return nil }
        let clock = Format.clock(time, calendar: calendar)
        if let feeling = found.feeling { return "\(clock) · \(feeling.words.lowercased())" }
        return found.caffeine.map { "\(clock) · \(Format.number($0))\u{00A0}mg" } ?? clock
    }

    /// Whether Today shows the card: a past night within the tags' 90 days; today's until noon, while
    /// nothing was tapped when Today opened (`kept` holds it open after a tap).
    static func isShown(_ tags: LastNightTags, today: Day, now: Date, kept: Bool, calendar: Calendar = .current) -> Bool {
        guard tags.day == today else { return tags.day < today && tags.day > today.adding(days: -TagEffect.days, calendar: calendar) }
        return calendar.component(.hour, from: now) < untilHour && (!tags.isTapped || kept)
    }

    /// The chip's words: "Alcohol · 2" while drinks are counted.
    func label(_ chip: Chip) -> String {
        chip.name == TagName.alcohol && chip.isOn ? drinks.map { "\(chip.name) · \($0)" } ?? chip.name : chip.name
    }

    var footer: String {
        rules + (chips.contains(where: \.isOwn) ? " Hold a tag of your own to take it off the card." : "")
    }

    private var rules: String {
        autos.isEmpty ? "Optional. A tap saves with Undo; tap again to remove."
            : "From Food: caffeine within \(hours(AutoTags.caffeineWindow)) h of bed, food within \(hours(AutoTags.mealWindow)) h. "
            + "From Workouts: a workout ending within \(hours(AutoTags.workoutWindow)) h. Rest mode counts as a sick day. "
            + "From Health: an unpleasant mood, or \(Format.number(AutoTags.mindfulMinimum)) min or more of mindful sessions, "
            + "logged the day before. Tap one to drop it for this night."
    }

    private func hours(_ seconds: TimeInterval) -> String { Format.number(seconds / 3_600) }
}
