import Foundation

/// The one-tap writes, each returning what it saved so the page can offer Undo; nil when it failed.
extension ScreenData {
    /// The meal you usually eat at this time of day, while it isn't logged yet.
    func usualMeal(now: Date, calendar: Calendar = .current) -> UsualMeal? {
        recentFood(now, calendar) { UsualMeal.current($0, foods: $1, now: now, calendar: calendar) }
    }

    /// The one coming up next, which the app icon offers.
    func nextUsualMeal(now: Date, calendar: Calendar = .current) -> UsualMeal? {
        recentFood(now, calendar) { UsualMeal.next($0, foods: $1, now: now, calendar: calendar) }
    }

    /// `slot`'s, while today's isn't logged yet.
    func usualMeal(_ slot: MealSlot, now: Date, calendar: Calendar = .current) -> UsualMeal? {
        recentFood(now, calendar) { UsualMeal.unlogged(slot, $0, foods: $1, now: now, calendar: calendar) }
    }

    private func recentFood(_ now: Date, _ calendar: Calendar, _ find: ([FoodEntry], [Food]) -> UsualMeal?) -> UsualMeal? {
        read("Foods") { context -> UsualMeal? in
            let log = FoodLog(context: context, calendar: calendar)
            return find(try log.entries(endingOn: Day(now, calendar: calendar), days: FoodPicker.recentDays + 1), try log.foods())
        } ?? nil
    }

    /// The day's kcal and protein left against its goal.
    func left(on day: Day) -> (kcal: Double?, protein: Double?) {
        FoodForm.left(goal: goal(on: day), eaten: NutrientTotals(entries(on: day).map(\.nutrients)).total)
    }

    /// The Today page of a day, from the Watch's synced history and the app's own logs.
    func today(sync: HealthSync, day: Day, now: Date) -> TodayModel {
        let lifts = lifts()
        return TodayModel.make(
            history: sync.history, profile: sync.profile, day: day, now: now, sleepTarget: preferences.sleepTarget,
            food: food(on: day, profile: sync.profile, history: sync.history), foodDays: foodDays(),
            splits: lifts.splits, finished: lifts.finished, isLifting: lifts.active != nil,
            weekday: preferences.weekday, units: preferences.units
        )
    }

    func log(_ meal: UsualMeal, on day: Day, now: Date = .now) -> [FoodEntry]? {
        made("Logging \(meal.slot.title.lowercased())") { context in
            let log = FoodLog(context: context)
            return try meal.items.map { try log.log($0.food, amount: $0.amount, slot: meal.slot, on: day, now: now) }
        }
    }

    /// The recent days before `day` with food, newest first.
    func pastDays(before day: Day, calendar: Calendar = .current) -> [FoodPicker.PastDay] {
        read("The food log") { context in
            FoodPicker.pastDays(try FoodLog(context: context, calendar: calendar)
                .entries(endingOn: day.adding(days: -1, calendar: calendar), days: FoodPicker.recentDays), before: day)
        } ?? []
    }

    /// Copies every meal of an earlier day into `day`.
    func copy(_ past: FoodPicker.PastDay, to day: Day) -> [FoodEntry]? {
        made("Copying the day") { context in
            let log = FoodLog(context: context)
            return try MealSlot.allCases.flatMap { slot in
                try log.copy(past.entries.filter { $0.slot == slot }, to: slot, on: day)
            }
        }
    }

    func logSaved(_ meal: SavedMeal, slot: MealSlot, on day: Day) -> [FoodEntry]? {
        made("Logging \(meal.name)") { try FoodLog(context: $0).log(meal, slot: slot, on: day) }
    }

    func weigh(_ value: Double, _ unit: MassUnit, at date: Date) -> WeightReading? {
        made("Saving the weigh-in") { try BodyLog(context: $0).logWeight(value, unit, at: date) }
    }
}
