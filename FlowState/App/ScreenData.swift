import Foundation
import Observation
import SwiftData

/// The owned data the screens read (preferences, today's food, the weight for the maintenance
/// estimate), loaded from the one store so the screens never touch SwiftData. A read that fails
/// is shown, never dropped.
@MainActor
@Observable
final class ScreenData {
    private(set) var preferences = Preferences()
    private(set) var error: String?
    private let container: ModelContainer?

    init(container: ModelContainer?, storeError: String?) {
        self.container = container
        error = storeError.map { "The store failed to open: \($0)" }
        reloadPreferences()
    }

    func reloadPreferences() {
        guard let container else { return }
        do {
            preferences = try Preferences.load(container.mainContext)
        } catch {
            self.error = "Preferences couldn't be read: \(error.localizedDescription)"
        }
    }

    func food(on day: Day, profile: Profile, history: [DailyInputs]) -> FoodToday {
        guard let container else { return .empty }
        do {
            let context = container.mainContext
            let log = FoodLog(context: context)
            let entries = try log.entries(on: day)
            let totals = NutrientTotals(entries.map(\.nutrients))
            let goal = try log.goal(on: day)?.targets
            let kilograms = BodyProgress.sevenDayMean(try BodyLog(context: context).readings(), endingOn: day)?.kilograms
            let digestion = entries.compactMap(\.nutrients.digestionEnergy).reduce(0, +)
            let maintenance = Maintenance.estimate(
                day, inputs: history.first { $0.day == day }, kilograms: kilograms, profile: profile, digestion: digestion
            ).value?.total
            return FoodToday(eaten: totals.total, entryCount: totals.entryCount, goal: goal, maintenance: maintenance)
        } catch {
            self.error = "Food couldn't be read: \(error.localizedDescription)"
            return .empty
        }
    }
}
