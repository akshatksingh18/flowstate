import AppIntents
import Foundation

/// Logs a meal said as one sentence, once its card is confirmed. A word that matches no food opens
/// the app on that question.
struct LogFoodIntent: AppIntent {
    static let title: LocalizedStringResource = "Log food"
    static let description = IntentDescription("Reads what you ate as one sentence against your own foods, shows it, and logs it when you say so.")
    static let supportedModes: IntentModes = [.background, .foreground(.dynamic)]

    @Parameter(title: "Meal", requestValueDialog: "What did you eat?") var meal: String

    static var parameterSummary: some ParameterSummary {
        Summary("Log \(\.$meal)")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog & ShowsSnippetIntent {
        let data = ScreenData.shared
        guard !data.preferences.gentle else { throw ShortcutFailure.mealPaused }
        let usual = FoodPicker.slot(at: .now)
        let choices = data.foodChoices(on: Day(.now), slot: usual)
        guard let reading = MealSentence.read(meal, choices, always: true) else {
            throw $meal.needsValueError("What did you eat?")
        }
        if let question = reading.question {
            try await ask(question)
            let words = ShortcutWords.unknownFood(question.name)
            return .result(dialog: "\(words)", snippetIntent: LoggedMealSnippet(entries: [], question: words))
        }
        let units = data.preferences.units
        let title = ShortcutWords.logTitle(reading.slot ?? usual)
        try await requestConfirmation(actionName: .log, dialog: "\(title)") {
            MealCard(title: title, lines: ShortcutWords.lines(reading, units: units), names: "",
                     energy: data.preferences.quiet ? nil : reading.total.energy.map { units.energyText($0) }, energyName: units.energyName,
                     note: ShortcutWords.leftAfter(reading.total, left: data.left(on: Day(.now)), units: units))
        }
        guard !data.preferences.gentle else { throw ShortcutFailure.mealPaused }
        guard let made = data.log(reading, slot: usual, on: Day(.now)) else {
            throw ShortcutFailure(text: data.error ?? "The meal couldn't be saved.")
        }
        QuickActionItems.refresh(data)
        return .result(dialog: "\((reading.slot ?? usual).title) logged", snippetIntent: LoggedMealSnippet(entries: made.map(\.id.uuidString)))
    }

    /// Opens the app on the sentence with its question.
    @MainActor
    private func ask(_ question: MealSentence.Item) async throws {
        LaunchRequest.shared.asked = .meal(meal)
        do {
            try await continueInForeground(alwaysConfirm: false)
        } catch {
            LaunchRequest.shared.asked = nil
            throw ShortcutFailure(text: ShortcutWords.unknownFood(question.name) + " Open FlowState and type the meal there.")
        }
    }
}
