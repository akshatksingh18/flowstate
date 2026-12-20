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

    /// Today's way back after a break from logging, with the usual meal from before the break.
    func wayBack(now: Date, calendar: Calendar = .current) -> WayBack? {
        let today = Day(now, calendar: calendar)
        let hidden = preferences.wayBackHiddenUntil
        return read("The food log") { context -> WayBack? in
            let log = FoodLog(context: context, calendar: calendar)
            let weighIns = try Self.weights(context, calendar: calendar).map(\.day)
            guard var back = WayBack.find(foodDays: try log.loggedDays(), weighIns: weighIns, hiddenUntil: hidden, today: today,
                                          calendar: calendar) else { return nil }
            if let last = back.lastFood {
                back.meal = try usualMeal(before: last.adding(days: 1, calendar: calendar), now: now, log, calendar)
            }
            return back
        } ?? nil
    }

    /// The usual meal for the time of day, or an earlier meal's, from the recent days before `day`.
    func usualMeal(before day: Day, now: Date, calendar: Calendar = .current) -> UsualMeal? {
        read("Foods") { try usualMeal(before: day, now: now, FoodLog(context: $0, calendar: calendar), calendar) } ?? nil
    }

    private func usualMeal(before day: Day, now: Date, _ log: FoodLog, _ calendar: Calendar) throws -> UsualMeal? {
        let entries = try log.entries(endingOn: day.adding(days: -1, calendar: calendar), days: FoodPicker.recentDays)
        let foods = try log.foods()
        return WayBack.slots(at: now, calendar: calendar).lazy
            .compactMap { UsualMeal.make(entries, foods: foods, slot: $0, today: day, calendar: calendar) }.first
    }

    private func recentFood(_ now: Date, _ calendar: Calendar, _ find: ([FoodEntry], [Food]) -> UsualMeal?) -> UsualMeal? {
        read("Foods") { context -> UsualMeal? in
            let log = FoodLog(context: context, calendar: calendar)
            return find(try log.entries(endingOn: Day(now, calendar: calendar), days: FoodPicker.recentDays + 1), try log.foods())
        } ?? nil
    }

    /// The day's kcal and protein left against its goal.
    func left(on day: Day) -> (kcal: Double?, protein: Double?) {
        guard !preferences.gentle else { return (nil, nil) }
        let sync = HealthSync.shared
        let book = diary(on: day, profile: sync.profile, history: sync.history)
        let totals = NutrientTotals(book.entries.map(\.nutrients))
        var target = book.goal
        if day == Day(.now), let allowance = book.bank?.todayAllowance { target?.energy = allowance }
        let result = FoodForm.left(goal: target, eaten: totals.total)
        return (preferences.quiet || !totals.isComplete(.energy) ? nil : result.kcal, result.protein)
    }

    /// The Today page of a day, from the Watch's synced history and the app's own logs.
    func today(sync: HealthSync, day: Day, now: Date) -> TodayModel {
        let lifts = lifts()
        return TodayModel.make(
            history: sync.history, profile: sync.profile, day: day, now: now, sleepTarget: preferences.sleepTarget,
            food: food(on: day, profile: sync.profile, history: sync.history), foodDays: foodDays(),
            splits: lifts.splits, finished: lifts.finished, isLifting: lifts.active != nil, treadmill: treadmillSessions(),
            weekPlan: preferences.schedule(on: day),
            weekday: preferences.weekday, units: preferences.units
        )
    }

    func log(_ meal: UsualMeal, on day: Day, now: Date = .now) -> [FoodEntry]? {
        made("Logging \(meal.slot.title.lowercased())") { context in
            let log = FoodLog(context: context)
            return try meal.items.map { try log.log($0.food, amount: $0.amount, slot: meal.slot, on: day, now: now) }
        }
    }

    /// `slot`'s fill-in list for `day`, from the recent days before it.
    func mealFill(_ slot: MealSlot, on day: Day, calendar: Calendar = .current) -> MealFill {
        read("Foods") { context -> MealFill in
            let log = FoodLog(context: context, calendar: calendar)
            let entries = try log.entries(endingOn: day.adding(days: -1, calendar: calendar), days: FoodPicker.recentDays)
            let list = try RecordStore<MealList>(context: context).all().first { $0.slot == slot }
            return MealFill.make(entries, foods: try log.foods(), slot: slot, today: day, list: list, calendar: calendar)
        } ?? MealFill(slot: slot, rows: [])
    }

    /// The food logged in the `days` days up to `now`'s; empty when it can't be read.
    func recentEntries(now: Date, days: Int, calendar: Calendar = .current) -> [FoodEntry] {
        read("The food log") { try FoodLog(context: $0, calendar: calendar).entries(endingOn: Day(now, calendar: calendar), days: days) } ?? []
    }

    /// Everything in My foods; empty when it can't be read.
    func myFoods() -> [Food] {
        read("Foods") { try FoodLog(context: $0).foods() } ?? []
    }

    /// Logs the filled-in amounts into the fill's meal; nil when none was typed or it failed.
    func log(_ fill: MealFill, amounts: [UUID: Double], on day: Day, now: Date = .now) -> [FoodEntry]? {
        guard !fill.items(amounts).isEmpty else { return nil }
        return made("Logging \(fill.slot.title.lowercased())") { context in
            let log = FoodLog(context: context)
            return try fill.items(amounts).map { try log.log($0.food, amount: $0.amount, slot: fill.slot, on: day, now: now) }
        }
    }

    /// Adds a food to `slot`'s fill-in list or takes one off.
    @discardableResult
    func changeMealList(_ slot: MealSlot, _ change: (inout MealList) -> Void) -> Bool {
        made("Changing the list") { context in
            let store = RecordStore<MealList>(context: context)
            var list = try store.all().first { $0.slot == slot } ?? MealList(slot: slot)
            change(&list)
            try store.save(list)
            return true
        } != nil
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
        repeatEntries(past.entries, slot: nil, on: day)
    }

    func repeatEntries(_ entries: [FoodEntry], slot: MealSlot?, on day: Day) -> [FoodEntry]? {
        guard !preferences.gentle, !entries.isEmpty else { return nil }
        return made("Repeating food") { try FoodLog(context: $0).repeatEntries(entries, slot: slot, on: day) }
    }

    func previewMeal(_ meal: SavedMeal, slot: MealSlot, on day: Day) -> [FoodEntry]? {
        read("Saved meal") { try FoodLog(context: $0).preview(meal, slot: slot, on: day) }
    }

    func weigh(_ value: Double, _ unit: MassUnit, at date: Date) -> WeightReading? {
        made("Saving the weigh-in") { try BodyLog(context: $0).logWeight(value, unit, at: date) }
    }
}

extension ScreenData {
    /// Keep the chosen calendar day across time zone changes.
    func personalNotes(on day: Day? = nil) -> [PersonalNote] {
        read("Notes") { context in
            let notes = try RecordStore<PersonalNote>(context: context).all()
            return notes.reversed().filter { day == nil || $0.day == day }
        } ?? []
    }

    func saveNote(_ note: PersonalNote) -> Bool {
        var copy = note
        copy.text = note.trimmed
        guard !copy.text.isEmpty else { return false }
        return write("Saving the note") { try RecordStore<PersonalNote>(context: $0).save(copy) }
    }

    func removeNote(_ note: PersonalNote) -> Bool {
        write("Removing the note") { try RecordStore<PersonalNote>(context: $0).delete(note.id) }
    }
}
