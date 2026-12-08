import Foundation

/// Night tags: what the tag rules read, a night's changes with Undo, and your own tags on the card.
extension ScreenData {
    /// The tags, food and rest days the rules read for the `days` nights ending on `day`.
    func tagLogs(endingOn day: Day, days: Int, calendar: Calendar = .current) -> TagLogs {
        let rest = preferences.rest(through: day, calendar: calendar)
        return read("Your tags") { context in
            let tags = try TagLog(context: context, calendar: calendar).nights(endingOn: day, days: days)
            // The evening before the first night too.
            let entries = try FoodLog(context: context, calendar: calendar).entries(endingOn: day, days: days + 1)
            var intake: [Day: [AutoTags.Intake]] = [:]
            for entry in entries {
                intake[entry.day, default: []].append(AutoTags.Intake(time: entry.eatenAt, energy: entry.nutrients.energy,
                                                                      caffeine: entry.nutrients.caffeine))
            }
            return TagLogs(tags: tags, intake: intake, rest: rest)
        } ?? TagLogs(rest: rest)
    }

    /// Changes one night's tags; returns what puts the night back, or nil when it failed.
    func changeTags(on day: Day, now: Date = .now, _ edit: (inout NightTags) -> Void) -> (@MainActor () -> Bool)? {
        guard let before = made("Saving the tag", { try TagLog(context: $0).change(day, now: now, edit) }) else { return nil }
        return { [weak self] in
            self?.made("Undoing it", { try TagLog(context: $0).restore(before, on: day) }) != nil
        }
    }

    /// Adds a tag of your own to the card; nil when it is empty, too long or already there.
    func addOwnTag(_ text: String) -> String? {
        guard let name = TagName.cleaned(text, existing: preferences.ownTags ?? []),
              setPreferences({ $0.ownTags = ($0.ownTags ?? []) + [name] }) else { return nil }
        return name
    }

    /// Takes one of your tags off the card (nights already tagged keep it); returns what puts it back.
    func removeOwnTag(_ name: String) -> (@MainActor () -> Bool)? {
        let before = preferences.ownTags
        guard setPreferences({ $0.ownTags = ($0.ownTags ?? []).filter { $0 != name } }) else { return nil }
        return { [weak self] in self?.setPreferences { $0.ownTags = before } ?? false }
    }
}
