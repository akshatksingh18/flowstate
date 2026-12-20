import AppIntents
import Foundation

/// Why a shortcut couldn't do its job, as Siri says it.
struct ShortcutFailure: Error, CustomLocalizedStringResourceConvertible {
    let text: String
    var localizedStringResource: LocalizedStringResource { "\(text)" }
    static let mealPaused = ShortcutFailure(text: "Gentle mode is on. You can leave a meal note in Food.")
}

/// Logs the usual meal of this time of day, once its card is confirmed.
struct LogUsualMealIntent: AppIntent {
    static let title: LocalizedStringResource = "Log my usual meal"
    static let description = IntentDescription("Shows the meal you usually eat at this time of day and logs it when you say so.")

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog & ShowsSnippetIntent {
        let data = ScreenData.shared
        guard !data.preferences.gentle else { throw ShortcutFailure.mealPaused }
        guard let meal = data.usualMeal(now: .now) else { throw ShortcutFailure(text: ShortcutWords.noUsualMeal) }
        let units = data.preferences.units
        try await requestConfirmation(actionName: .log, dialog: "\(meal.title)?") {
            MealCard(title: "\(meal.title)?", names: meal.names, energy: data.preferences.quiet ? nil : meal.nutrients.energy.map { units.energyText($0) },
                     energyName: units.energyName, note: ShortcutWords.leftAfter(meal.nutrients, left: data.left(on: Day(.now)), units: units))
        }
        guard !data.preferences.gentle else { throw ShortcutFailure.mealPaused }
        guard let made = data.log(meal, on: Day(.now)) else { throw ShortcutFailure(text: data.error ?? "The meal couldn't be saved.") }
        QuickActionItems.refresh(data)
        return .result(dialog: "\(meal.slot.title) logged", snippetIntent: LoggedMealSnippet(entries: made.map(\.id.uuidString)))
    }
}

/// The card after logging; it is drawn again when Undo is tapped.
struct LoggedMealSnippet: SnippetIntent {
    static let title: LocalizedStringResource = "Logged meal"
    static let isDiscoverable = false

    @Parameter(title: "Entries") var entries: [String]
    /// Said instead when nothing was logged because the app was opened to ask something.
    @Parameter(title: "Question") var question: String?

    init() {}

    init(entries: [String], question: String? = nil) {
        self.entries = entries
        self.question = question
    }

    @MainActor
    func perform() async throws -> some IntentResult & ShowsSnippetView {
        let data = ScreenData.shared
        if let question {
            return .result(view: MealCard(title: "One thing to answer", names: question, energy: nil, energyName: "", note: nil))
        }
        let units = data.preferences.units
        let logged = data.entries(on: Day(.now)).filter { entries.contains($0.id.uuidString) }
        let left = data.left(on: Day(.now))
        let total = NutrientTotals(logged.map(\.nutrients)).total
        return .result(view: MealCard(
            title: logged.first.map { "\($0.slot.title) logged" } ?? "Taken back",
            names: logged.isEmpty ? "Nothing was logged" : logged.map(\.name).joined(separator: ", "),
            energy: data.preferences.quiet || logged.isEmpty ? nil : total.energy.map { units.energyText($0) }, energyName: units.energyName,
            note: FoodModel.leftLine(kcal: left.kcal, protein: left.protein, added: Nutrients(), isToday: true, units: units),
            undo: logged.isEmpty ? nil : UndoMealIntent(entries: entries)
        ))
    }
}

/// Takes back what a meal's shortcut just logged.
struct UndoMealIntent: AppIntent {
    static let title: LocalizedStringResource = "Undo logged meal"
    static let isDiscoverable = false

    @Parameter(title: "Entries") var entries: [String]

    init() {}

    init(entries: [String]) {
        self.entries = entries
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        let data = ScreenData.shared
        let logged = data.entries(on: Day(.now)).filter { entries.contains($0.id.uuidString) }
        guard logged.isEmpty || data.delete(logged) else { throw ShortcutFailure(text: data.error ?? "It couldn't be taken back.") }
        QuickActionItems.refresh(data)
        return .result()
    }
}
