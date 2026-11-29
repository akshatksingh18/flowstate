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

    /// Today's food card: the day's totals, goal, maintenance estimate and the week's bank.
    func food(on day: Day, profile: Profile, history: [DailyInputs]) -> FoodToday {
        let diary = diary(on: day, profile: profile, history: history)
        let totals = NutrientTotals(diary.entries.map(\.nutrients))
        return FoodToday(eaten: totals.total, entryCount: totals.entryCount, goal: diary.goal,
                         maintenance: diary.maintenance?.value?.total, bank: diary.bank)
    }

    /// One day's diary for the Food page, with the week's bank as of that day.
    func diary(on day: Day, profile: Profile, history: [DailyInputs], calendar: Calendar = .current) -> FoodDiary {
        guard let container else { return .empty(day) }
        do {
            let context = container.mainContext
            let log = FoodLog(context: context, calendar: calendar)
            let readings = try BodyLog(context: context).readings()
            let byDay = Dictionary(history.map { ($0.day, $0) }, uniquingKeysWith: { _, last in last })

            func estimate(_ day: Day, _ entries: [FoodEntry]) -> (ScoreOutcome<Maintenance>, Double?) {
                let kilograms = BodyProgress.sevenDayMean(readings, endingOn: day, calendar: calendar)?.kilograms
                let digestion = entries.compactMap(\.nutrients.digestionEnergy).reduce(0, +)
                return (Maintenance.estimate(day, inputs: byDay[day], kilograms: kilograms, profile: profile, digestion: digestion), kilograms)
            }

            let entries = try log.entries(on: day)
            let (maintenance, kilograms) = estimate(day, entries)

            // The week up to this day, for the bank.
            let weekStart = day.weekStart(weekday: preferences.weekday, calendar: calendar)
            var eaten: [Day: Double] = [:]
            var estimates: [Day: Double] = [:]
            var goals: [Day: Double] = [:]
            for offset in 0..<7 {
                let other = weekStart.adding(days: offset, calendar: calendar)
                goals[other] = try log.goal(on: other)?.targets.energy
                guard other <= day else { continue }
                let own = try other == day ? entries : log.entries(on: other)
                guard !own.isEmpty else { continue }
                eaten[other] = own.compactMap(\.nutrients.energy).reduce(0, +)
                if other < day { estimates[other] = estimate(other, own).0.value?.total }
            }
            let bank = CalorieBank.make(
                today: day, weekday: preferences.weekday, goal: { goals[$0] }, eaten: eaten, maintenance: estimates,
                bmr: maintenance.value?.bmr, spread: preferences.spread == .whole ? .whole : .even, calendar: calendar
            )

            let foods = Dictionary(try log.foods().map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            let meals = try log.meals().map { meal in
                FoodDiary.MealOption(name: meal.name, nutrients: NutrientTotals(meal.items.compactMap { item in
                    foods[item.foodID]?.nutrients(amount: item.amount)
                }).total)
            }
            return FoodDiary(day: day, entries: entries, goal: try log.goal(on: day)?.targets, maintenance: maintenance,
                             kilograms: kilograms, profile: profile, bank: bank,
                             spread: preferences.spread == .whole ? .whole : .even, meals: meals)
        } catch {
            self.error = "Food couldn't be read: \(error.localizedDescription)"
            return .empty(day)
        }
    }
}
