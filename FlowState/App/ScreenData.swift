import Foundation
import Observation
import SwiftData

/// The owned data the screens read and write (preferences, the food diary, the lift log, body
/// tracking, what Trends needs), through the one store so the screens never touch SwiftData. A
/// read or write that fails is shown, never dropped.
@MainActor
@Observable
final class ScreenData {
    private(set) var preferences = Preferences()
    private(set) var error: String?
    /// Bumped after every write, so screens that list owned data reload.
    private(set) var revision = 0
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

    /// Today's food card: the day's totals, goal, calories burned and the week's bank.
    func food(on day: Day, profile: Profile, history: [DailyInputs]) -> FoodToday {
        let diary = diary(on: day, profile: profile, history: history)
        let totals = NutrientTotals(diary.entries.map(\.nutrients))
        let energy = diary.energy?.value
        return FoodToday(eaten: totals.total, entryCount: totals.entryCount, goal: diary.goal,
                         maintenance: energy?.total, bank: diary.bank,
                         appleEnergy: energy?.appleEnergy, byMidnight: energy?.byMidnight, sessions: energy?.sessions ?? [],
                         lastCaffeine: diary.entries.filter { ($0.nutrients.caffeine ?? 0) > 0 }.map(\.eatenAt).max())
    }

    /// The days with food logged, for Today's food streak.
    func foodDays() -> Set<Day> {
        read("The food log") { try FoodLog(context: $0).loggedDays() } ?? []
    }

    /// One day's diary for the Food page, with the week's bank as of that day.
    func diary(on day: Day, profile: Profile, history: [DailyInputs], calendar: Calendar = .current) -> FoodDiary {
        guard let container else { return .empty(day) }
        do {
            let context = container.mainContext
            let log = FoodLog(context: context, calendar: calendar)
            let book = try energyBook(context, profile: profile, history: history, calendar: calendar)
            let readings = book.readings
            let learned = try learned(before: day, log, readings: readings, calendar: calendar)
            let past = try log.entries(endingOn: day.adding(days: -1, calendar: calendar), days: LearnedMaintenance.windowDays)
            let models = book.models(before: day, food: past)
            let match = Energy.offset(learned: learned, models: Array(models.values))

            let entries = try log.entries(on: day)
            let (energy, kilograms) = book.energy(day, entries: entries, offset: match)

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
                if other < day { estimates[other] = book.energy(other, entries: own, offset: match).0.value?.total }
            }
            let bank = CalorieBank.make(
                today: day, weekday: preferences.weekday, goal: { goals[$0] }, eaten: eaten, maintenance: estimates,
                bmr: energy.value?.person.bmr, spread: preferences.spread == .whole ? .whole : .even, calendar: calendar
            )

            let foods = Dictionary(try log.foods().map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            let meals = try log.meals().map { meal in
                FoodDiary.MealOption(name: meal.name, nutrients: NutrientTotals(meal.items.compactMap { item in
                    foods[item.foodID]?.nutrients(amount: item.amount)
                }).total, meal: meal)
            }
            let goal = try log.goal(on: day)?.targets
            var checkIn: GoalCheckIn?
            if day == Day(.now, calendar: calendar) {
                let phase = try BodyLog(context: context, calendar: calendar).phase(on: day)
                checkIn = GoalCheckIn.find(today: day, weekday: preferences.weekday, phase: phase, learned: learned, goal: goal?.energy,
                                           trend: BodyProgress.trend(readings, endingOn: day, calendar: calendar),
                                           answered: preferences.checkInWeek, calendar: calendar)
            }
            return FoodDiary(day: day, entries: entries, goal: goal, energy: energy,
                             kilograms: kilograms, profile: profile, bank: bank,
                             spread: preferences.spread == .whole ? .whole : .even, meals: meals,
                             learned: learned, mass: BodyProgress.displayUnit(readings, preferred: preferences.massUnit),
                             checkIn: checkIn)
        } catch {
            self.error = "Food couldn't be read: \(error.localizedDescription)"
            return .empty(day)
        }
    }

    // MARK: Food writes

    /// What the add-food list offers on `day`: foods usual for `slot` and recent ones, My foods and
    /// saved meals.
    func foodChoices(on day: Day, slot: MealSlot, calendar: Calendar = .current) -> FoodPicker.Choices {
        read("Foods") { context in
            let log = FoodLog(context: context, calendar: calendar)
            return FoodPicker.choices(entries: try log.entries(endingOn: day, days: FoodPicker.recentDays), foods: try log.foods(),
                                      meals: try log.meals(), slot: slot, words: try log.words(), recipes: try RecipeLog(context: context).recipes())
        } ?? .empty
    }

    func entries(on day: Day) -> [FoodEntry] {
        read("The food log") { try FoodLog(context: $0).entries(on: day) } ?? []
    }

    /// Each meal's earlier days, of the recent ones, for copying into `day`.
    func pastMeals(before day: Day, calendar: Calendar = .current) -> [MealSlot: [FoodPicker.PastMeal]] {
        read("The food log") { context in
            let entries = try FoodLog(context: context, calendar: calendar)
                .entries(endingOn: day.adding(days: -1, calendar: calendar), days: FoodPicker.recentDays)
            return Dictionary(uniqueKeysWithValues: MealSlot.allCases.map {
                ($0, FoodPicker.pastMeals(entries, slot: $0, before: day))
            })
        } ?? [:]
    }

    func food(barcode: String) -> Food? {
        read("Foods") { try FoodLog(context: $0).food(barcode: barcode) } ?? nil
    }

    func goal(on day: Day) -> Nutrients? {
        read("The goal") { try FoodLog(context: $0).goal(on: day)?.targets } ?? nil
    }

    @discardableResult
    func log(_ food: Food, amount: Double, slot: MealSlot, on day: Day) -> Bool {
        write("Logging \(food.name)") { _ = try FoodLog(context: $0).log(food, amount: amount, slot: slot, on: day) }
    }

    @discardableResult
    func log(_ meal: SavedMeal, slot: MealSlot, on day: Day) -> Bool {
        write("Logging \(meal.name)") { _ = try FoodLog(context: $0).log(meal, slot: slot, on: day) }
    }

    @discardableResult
    func copy(_ entries: [FoodEntry], to slot: MealSlot, on day: Day) -> Bool {
        write("Copying the meal") { _ = try FoodLog(context: $0).copy(entries, to: slot, on: day) }
    }

    /// Saves to My foods; returns the food as stored, or nil when it failed.
    func save(_ food: Food) -> Food? {
        var saved = food
        saved.name = food.name.trimmingCharacters(in: .whitespacesAndNewlines)
        saved.category = food.category.trimmingCharacters(in: .whitespacesAndNewlines)
        return write("Saving \(saved.name)") { try FoodLog(context: $0).save(saved) } ? saved : nil
    }

    func deleteFood(_ id: UUID) {
        write("Deleting the food") { try FoodLog(context: $0).deleteFood(id) }
    }

    /// Changes an entry's amount, meal and day; its nutrients scale with the amount.
    @discardableResult
    func update(_ entry: FoodEntry, amount: Double, slot: MealSlot, day: Day) -> Bool {
        var changed = entry
        changed.slot = slot
        changed.day = day
        return write("Saving \(entry.name)") { try FoodLog(context: $0).update(changed, amount: amount) }
    }

    @discardableResult
    func delete(_ entries: [FoodEntry]) -> Bool {
        write(entries.count == 1 ? "Deleting \(entries[0].name)" : "Deleting the meal") { context in
            let log = FoodLog(context: context)
            for entry in entries { try log.delete(entry) }
        }
    }

    /// Saves a meal's logged entries as a saved meal; entries whose food was deleted are left out.
    @discardableResult
    func saveMeal(name: String, slot: MealSlot, entries: [FoodEntry]) -> Bool {
        guard let foods = read("Foods", { try FoodLog(context: $0).foods() }) else { return false }
        let items = FoodPicker.mealItems(entries, foods: foods)
        guard !items.isEmpty else {
            error = "Nothing in this meal can be saved: its foods are no longer in My foods."
            return false
        }
        return write("Saving the meal") { try FoodLog(context: $0).save(SavedMeal(id: UUID(), name: name, slot: slot, items: items, createdAt: .now)) }
    }

    func deleteMeal(_ id: UUID) {
        write("Deleting the saved meal") { try FoodLog(context: $0).deleteMeal(id) }
    }

    @discardableResult
    func setGoal(_ targets: Nutrients, from day: Day) -> Bool {
        write("Saving the goal") { try FoodLog(context: $0).setGoal(targets, from: day) }
    }

    // MARK: Lifts

    /// The lift log as the Lifts page needs it: the active session, finished ones (newest
    /// first) and the split's workouts in rotation order.
    struct Lifts: Equatable {
        var active: LiftWorkout?
        var finished: [LiftWorkout]
        var splits: [LiftSplit]
        /// Each exercise's note, by `LiftName.key`.
        var notes: [String: String] = [:]

        /// The note for the exercise named `name`, if one was written.
        func note(_ name: String) -> String? { notes[LiftName.key(name)] }

        static let empty = Lifts(active: nil, finished: [], splits: [])
    }

    func lifts() -> Lifts {
        read("The lift log") { context in
            let log = LiftLog(context: context)
            return Lifts(active: try log.active(), finished: try log.finished(), splits: LiftPlan.ordered(try log.splits()),
                         notes: try log.notes())
        } ?? .empty
    }

    /// Writes an exercise's note; empty text deletes it.
    @discardableResult
    func setNote(_ text: String, for name: String) -> Bool {
        write("Saving the note") { try LiftLog(context: $0).setNote(text, for: name) }
    }

    @discardableResult
    /// Starts a session; with `minutes`, a short one of the split (`LiftPlan.short`).
    func startLift(_ split: LiftSplit?, minutes: Int? = nil) -> Bool {
        write("Starting the session") { _ = try LiftLog(context: $0).start(split: split, minutes: minutes) }
    }

    /// Applies one change to the stored copy of a session (the screen's may be a reload behind)
    /// and saves it.
    @discardableResult
    func changeLift(_ workout: LiftWorkout, _ what: String, _ change: (inout LiftWorkout) throws -> Void) -> Bool {
        write(what) { context in
            var changed = try RecordStore<LiftWorkout>(context: context).value(workout.id) ?? workout
            try change(&changed)
            try LiftLog(context: context).save(changed)
        }
    }

    /// Finishes the session; returns it as saved, or nil when it failed or had no sets.
    func finishLift(_ workout: LiftWorkout) -> LiftWorkout? {
        var finished: LiftWorkout?
        write("Finishing the session") { context in
            let log = LiftLog(context: context)
            try log.finish(try RecordStore<LiftWorkout>(context: context).value(workout.id) ?? workout)
            finished = try log.finished().first { $0.id == workout.id }
        }
        return finished
    }

    func deleteLift(_ id: UUID) {
        write("Deleting the session") { try LiftLog(context: $0).delete(id) }
    }

    @discardableResult
    func save(_ split: LiftSplit) -> Bool {
        write("Saving \(split.name.isEmpty ? "the workout" : split.name)") { try LiftLog(context: $0).save(split) }
    }

    func deleteSplit(_ id: UUID) {
        write("Deleting the workout") { try LiftLog(context: $0).deleteSplit(id) }
    }

    /// Saves the rotation order as each workout's position.
    func reorder(_ splits: [LiftSplit]) {
        write("Reordering the split") { context in
            let log = LiftLog(context: context)
            for (index, split) in splits.enumerated() where split.position != index {
                var placed = split
                placed.position = index
                try log.save(placed)
            }
        }
    }

    // MARK: Body

    /// Everything the Body page shows: weigh-ins, tape sessions, photos, goal phases, and the
    /// food log's last four weeks for the scale check.
    struct BodyRecords: Equatable {
        var readings: [WeightReading]
        /// Newest first.
        var measurements: [BodyMeasurement]
        /// Oldest first.
        var photos: [ProgressPhoto]
        var phases: [GoalPhase]
        var scale: BodyProgress.ScaleCheck?
        var foodGoal: Double?
        var maintenance: Double?
        /// The food of the four weeks before today, by day.
        var food: [Day: NutrientTotals] = [:]
        var learned: LearnedMaintenance?

        static let empty = BodyRecords(readings: [], measurements: [], photos: [], phases: [], scale: nil, foodGoal: nil, maintenance: nil)
    }

    func body(on day: Day, profile: Profile, history: [DailyInputs], calendar: Calendar = .current) -> BodyRecords {
        read("Body") { context in
            let body = BodyLog(context: context, calendar: calendar)
            let food = FoodLog(context: context, calendar: calendar)
            let book = try energyBook(context, profile: profile, history: history, calendar: calendar)
            let readings = book.readings
            var eaten: [Day: Double] = [:]
            var estimates: [Day: Double] = [:]
            // The four weeks before today: today's food and burn are still adding up.
            let first = day.adding(days: -BodyProgress.trendDays, calendar: calendar), yesterday = day.adding(days: -1, calendar: calendar)
            let past = try food.entries(endingOn: day, days: BodyProgress.trendDays + 2).filter { $0.day >= first && $0.day <= yesterday }
            for (other, entries) in Dictionary(grouping: past, by: \.day) {
                eaten[other] = entries.compactMap(\.nutrients.energy).reduce(0, +)
                // Unmatched: the scale check tests the model against the scale the match comes from.
                estimates[other] = book.energy(other, entries: entries, offset: nil).0.value?.model
            }
            let learned = try learned(before: day, food, readings: readings, calendar: calendar)
            let window = try food.entries(endingOn: day.adding(days: -1, calendar: calendar), days: LearnedMaintenance.windowDays)
            let offset = Energy.offset(learned: learned, models: Array(book.models(before: day, food: window).values))
            let today = book.energy(day, entries: try food.entries(on: day), offset: offset)
            return BodyRecords(readings: readings, measurements: try body.measurements(), photos: try body.photos(), phases: try body.phases(),
                               scale: BodyProgress.scaleCheck(eaten: eaten, maintenance: estimates),
                               foodGoal: try food.goal(on: day)?.targets.energy, maintenance: today.0.value?.total,
                               food: FoodDays.totals(past), learned: learned)
        } ?? .empty
    }

    /// Every weigh-in, other apps' from Apple Health included, oldest first.
    func weighIns() -> [WeightReading] {
        read("Weigh-ins") { try Self.weights($0) } ?? []
    }

    /// FlowState's weigh-ins merged with the weights other apps wrote to Apple Health.
    static func weights(_ context: ModelContext, calendar: Calendar = .current) throws -> [WeightReading] {
        BodyProgress.merged(try BodyLog(context: context, calendar: calendar).readings(),
                            health: try HealthWeightStore(context: context).all(), calendar: calendar)
    }

    @discardableResult
    func logWeight(_ value: Double, _ unit: MassUnit, at date: Date) -> Bool {
        write("Saving the weigh-in") { _ = try BodyLog(context: $0).logWeight(value, unit, at: date) }
    }

    @discardableResult
    func correctWeight(_ reading: WeightReading, to value: Double, _ unit: MassUnit) -> Bool {
        write("Correcting the weigh-in") { context in
            let current = try RecordStore<WeightReading>(context: context).value(reading.id) ?? reading
            try BodyLog(context: context).correctWeight(current, to: value, unit)
        }
    }

    @discardableResult
    func deleteWeight(_ id: UUID) -> Bool {
        write("Deleting the weigh-in") { try BodyLog(context: $0).deleteWeight(id) }
    }

    @discardableResult
    func save(_ measurement: BodyMeasurement) -> Bool {
        write("Saving the measurements") { try BodyLog(context: $0).save(measurement) }
    }

    func deleteMeasurement(_ id: UUID) {
        write("Deleting the measurements") { try BodyLog(context: $0).deleteMeasurement(id) }
    }

    @discardableResult
    func addPhoto(_ data: Data, pose: PhotoPose, at date: Date) -> Bool {
        write("Saving the \(pose.rawValue) photo") { _ = try BodyLog(context: $0).addPhoto(data, pose: pose, takenAt: date) }
    }

    func deletePhoto(_ id: UUID) {
        write("Deleting the photo") { try BodyLog(context: $0).deletePhoto(id) }
    }

    /// Starts `phase` on `day`; `rate` is the kg per week to move, unsigned.
    @discardableResult
    func setPhase(_ phase: GoalPhase.Phase, from day: Day, goal: Double? = nil, rate: Double?, endDay: Day?) -> Bool {
        write("Saving the body goal") { context in
            try BodyLog(context: context).setPhase(phase, from: day, targetKilograms: phase == .maintain ? nil : goal,
                                                   ratePerWeek: GoalPhase.rate(rate, for: phase),
                                                   endDay: phase == .maintain ? nil : endDay)
        }
    }

    // MARK: Trends

    struct TrendRecords: Equatable {
        let readings: [WeightReading]
        /// What was eaten on each day with food logged.
        let eaten: [Day: Nutrients]

        static let empty = TrendRecords(readings: [], eaten: [:])
    }

    /// Weigh-ins and the `days` of food ending `day`, for Trends.
    func trends(on day: Day, days: Int, calendar: Calendar = .current) -> TrendRecords {
        read("Trends") { context in
            let entries = try FoodLog(context: context, calendar: calendar).entries(endingOn: day, days: days)
            let eaten = Dictionary(grouping: entries, by: \.day).mapValues { NutrientTotals($0.map(\.nutrients)).total }
            return TrendRecords(readings: try Self.weights(context, calendar: calendar), eaten: eaten)
        } ?? .empty
    }

    // MARK: Settings

    /// Changes and saves the preferences; on failure they stay as they were.
    @discardableResult
    func setPreferences(_ change: (inout Preferences) -> Void) -> Bool {
        var updated = preferences
        change(&updated)
        let saved = write("Saving the setting") { try updated.save($0) }
        if saved { preferences = updated }
        return saved
    }

    /// The whole store as an encrypted backup file, or nil with the reason in `error`.
    func exportBackup(passphrase: String) -> Data? {
        guard let container else {
            error = "The backup failed: the store isn't open."
            return nil
        }
        do {
            let file = try Backup.export(container.mainContext, passphrase: passphrase)
            error = nil
            return file
        } catch {
            self.error = "The backup failed. \(Backup.message(error))"
            return nil
        }
    }

    /// Replaces everything with the backup's contents; a wrong password or damaged file changes
    /// nothing and says why.
    func restoreBackup(_ file: Data, passphrase: String) -> Backup.RestoreSummary? {
        guard let container else {
            error = "The restore failed: the store isn't open."
            return nil
        }
        do {
            let summary = try Backup.restore(file, passphrase: passphrase, into: container.mainContext)
            revision += 1
            error = nil
            reloadPreferences()
            return summary
        } catch {
            self.error = "The restore failed. \(Backup.message(error))"
            return nil
        }
    }

    /// Shows a failure from work done outside the store, such as a Health write.
    func report(_ message: String) {
        error = message
    }

    // MARK: Helpers

    /// The calories burned as learned from the four weeks before `day`.
    private func learned(before day: Day, _ log: FoodLog, readings: [WeightReading], calendar: Calendar) throws -> LearnedMaintenance? {
        let past = try log.entries(endingOn: day.adding(days: -1, calendar: calendar), days: LearnedMaintenance.windowDays)
        return LearnedMaintenance.learn(before: day, food: FoodDays.totals(past), readings: readings, calendar: calendar)
    }

    func read<T>(_ what: String, _ body: (ModelContext) throws -> T) -> T? {
        guard let container else { return nil }
        do {
            return try body(container.mainContext)
        } catch {
            self.error = "\(what) couldn't be read: \(error.localizedDescription)"
            return nil
        }
    }

    /// Runs one write; on success bumps `revision` and clears the last failure.
    @discardableResult
    private func write(_ what: String, _ body: (ModelContext) throws -> Void) -> Bool {
        made(what, body) != nil
    }

    /// A write that returns what it saved, or nil when it failed.
    func made<T>(_ what: String, _ body: (ModelContext) throws -> T) -> T? {
        guard let container else {
            error = "\(what) failed: the store isn't open."
            return nil
        }
        do {
            let value = try body(container.mainContext)
            revision += 1
            error = nil
            return value
        } catch {
            self.error = "\(what) failed: \(error.localizedDescription)"
            return nil
        }
    }
}
