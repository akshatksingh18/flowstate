import Foundation

/// The tags tapped for one night, kept on the morning it ended (the day its Recovery belongs to).
/// Automatic tags are worked out from the logs each time; one dropped for this night is kept in
/// `dropped`. FlowState's own data: in the backup and the spreadsheet, never written to Health.
struct NightTags: StoredValue {
    static let kind = "nightTags"

    let id: UUID
    let day: Day
    /// Tag names tapped for this night, in the order tapped.
    var tapped: [String]
    /// Drinks that night, when Alcohol is tapped.
    var drinks: Int?
    /// Automatic tags dropped for this night.
    var dropped: [String]
    var updatedAt: Date

    var date: Date { day.start() }

    init(id: UUID = UUID(), day: Day, tapped: [String] = [], drinks: Int? = nil, dropped: [String] = [], updatedAt: Date) {
        self.id = id
        self.day = day
        self.tapped = tapped
        self.drinks = drinks
        self.dropped = dropped
        self.updatedAt = updatedAt
    }

    var isEmpty: Bool { tapped.isEmpty && dropped.isEmpty }

    /// Taps `name` on, or off when it is on; Alcohol starts at one drink and loses its count when off.
    mutating func toggle(_ name: String) {
        if let index = tapped.firstIndex(of: name) {
            tapped.remove(at: index)
            if name == TagName.alcohol { drinks = nil }
        } else {
            tapped.append(name)
            if name == TagName.alcohol { drinks = drinks ?? 1 }
        }
    }

    /// What `turnOn` changed.
    enum Change: Equatable {
        case tagged, drinks, already
    }

    /// Turns `name` on, never off, with Alcohol's drinks when given (Siri's way to tag).
    mutating func turnOn(_ name: String, drinks count: Int? = nil) -> Change {
        let had = tapped.contains(name)
        let before = drinks
        if !had { toggle(name) }
        if name == TagName.alcohol, let count { setDrinks(count) }
        if !had { return .tagged }
        return drinks == before ? .already : .drinks
    }

    /// Drops an automatic tag for this night, or brings it back.
    mutating func toggleDropped(_ name: String) {
        if let index = dropped.firstIndex(of: name) { dropped.remove(at: index) } else { dropped.append(name) }
    }

    /// Drinks between 1 and `TagName.maximumDrinks`.
    mutating func setDrinks(_ count: Int) {
        drinks = min(max(count, 1), TagName.maximumDrinks)
    }
}

/// The tags FlowState names, and the rules for one you type.
enum TagName {
    static let alcohol = "Alcohol"
    static let travel = "Travel"
    static let stress = "Stress"
    static let lateCaffeine = "Late caffeine"
    static let lateMeal = "Late meal"
    static let lateWorkout = "Late workout"
    static let ill = "Ill"
    static let lowMood = "Low mood"
    static let mindful = "Mindful"

    /// Offered on the card to tap, before your own.
    static let offered = [alcohol, travel, stress]
    /// Worked out from the logs, never tapped.
    static let automatic = [lateCaffeine, lateMeal, lateWorkout, ill, lowMood, mindful]
    /// Tags from the food diary, which say nothing about a night without food logged.
    static let fromFood: Set<String> = [lateCaffeine, lateMeal]

    /// The words on screen. "Ill" stays the stored name, but reads as three bars in the app's font.
    static func shown(_ name: String) -> String { name == ill ? "Sick day" : name }

    /// The tags one can tap: the offered ones, then your own.
    static func tappable(own: [String]) -> [String] {
        offered + own.filter { !offered.contains($0) }
    }

    /// The Tags page's row for the nights without a tag.
    static let reserved = "Other nights"
    static let maximumLength = 24
    static let maximumDrinks = 20

    /// A typed tag, trimmed; nil when empty, too long, or one that already exists in any case.
    static func cleaned(_ text: String, existing: [String]) -> String? {
        let name = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, name.count <= maximumLength else { return nil }
        let taken = (offered + automatic + automatic.map(shown) + existing + [reserved]).map { $0.lowercased() }
        return taken.contains(name.lowercased()) ? nil : name
    }
}
