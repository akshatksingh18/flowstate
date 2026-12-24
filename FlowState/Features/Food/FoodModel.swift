import Foundation

/// One day's food as the store holds it, loaded by `ScreenData` for the Food page.
struct FoodDiary: Equatable {
    /// A saved meal with its nutrients summed from My foods, for the dinner idea.
    struct MealOption: Equatable {
        let name: String
        let nutrients: Nutrients
        /// What its + logs.
        var meal: SavedMeal?
    }

    let day: Day
    let entries: [FoodEntry]
    let goal: Nutrients?
    /// The day's calories burned; nil when the store couldn't be read.
    let energy: ScoreOutcome<Energy>?
    /// The seven-day mean weigh-in behind the estimate.
    let kilograms: Double?
    let profile: Profile
    /// The week as of this day; nil without a goal.
    let bank: CalorieBank?
    let spread: CalorieBank.Spread
    let meals: [MealOption]
    /// The calories burned as learned from the four weeks before; nil until there is enough.
    var learned: LearnedMaintenance?
    /// The unit a weekly weight change reads in.
    var mass: MassUnit = .kg
    /// This week's goal check-in; only on today, until answered.
    var checkIn: GoalCheckIn?
    /// The day's first to last meal, with the 7 days before's average; nil without two meals.
    var window: EatingWindow.Week?
    /// Whether the whole bank goes to this day, as chosen on the Calorie bank card.
    var allToday = false

    static func empty(_ day: Day) -> FoodDiary {
        FoodDiary(day: day, entries: [], goal: nil, energy: nil, kilograms: nil, profile: Profile(), bank: nil,
                  spread: .even, meals: [])
    }
}

/// Everything the Food page shows for one day, computed without SwiftUI.
struct FoodModel: Equatable {
    struct Macro: Equatable {
        let name: String
        let eaten: Double
        let goal: Double?
        var complete = true
        /// Whether any food gave it; "0 g" would claim a value nobody entered.
        var known = true

        var amount: String { known ? Format.number(eaten) : "—" }
    }

    struct Line: Equatable {
        let label: String
        let sub: String
        /// kcal; nil when no item in the line has a calorie value.
        let kcal: Double?
    }

    struct Meal: Equatable {
        let slot: MealSlot
        let title: String
        let kcal: Double
        let lines: [Line]
        /// The entries behind each line, in the same order: one, or a saved meal's group.
        let lineEntries: [[FoodEntry]]

        var entries: [FoodEntry] { lineEntries.flatMap { $0 } }
    }

    struct Row: Equatable {
        let label: String
        let sub: String
        let value: String
        var emphasised = false
    }

    struct Bar: Equatable {
        let label: String
        /// kcal; nil when nothing was logged or the day hasn't come.
        let eaten: Double?
        let isToday: Bool
    }

    struct Bank: Equatable {
        /// Today's choice between sharing the bank over the days left and using it all today.
        struct Choice: Equatable {
            let daysLeft: Int
            let allToday: Bool
        }

        let range: String
        let weekLeft: Double
        let banked: Double
        let goal: Double
        let allowance: Double
        let bars: [Bar]
        /// The week's rows: its goal, what's eaten, and the gap to calories burned.
        let rows: [Row]
        /// The Calorie bank card: "Since Sun", what's banked, and what today can eat.
        let since: String
        let saved: Row
        let today: Row
        /// nil when there's nothing to choose: nothing banked, the last day, or All at once in Settings.
        let choice: Choice?
    }

    /// The learned calories in words.
    struct Learned: Equatable {
        let value: String
        let source: String
        let range: String
        /// Where the goal leads; nil without one.
        let goal: String?
    }

    struct Dinner: Equatable {
        struct Option: Equatable {
            let label: String
            let sub: String
            let value: String
            let meal: SavedMeal?
        }

        let protein: Double
        let kcal: Double
        let options: [Option]
    }

    let eaten: Double
    let goal: Double?
    let macros: [Macro]
    let summary: String
    let meals: [Meal]
    let bank: Bank?
    /// The chosen bank distribution overrides the base target only on the current day.
    var budget: Double? { bank?.allowance ?? goal }
    var remaining: Double? { budget.map { $0 - eaten } }
    var usesBank: Bool {
        guard let goal, let budget else { return false }
        return abs(budget - goal) >= 0.5
    }
    var incompleteEnergy = false

    let dinner: Dinner?
    let burned: BurnedModel?
    /// Why the calories burned aren't shown; nil when they are.
    let burnedNote: String?
    let learned: Learned?
    /// Protein meal by meal against 0.4 g/kg; nil without a weight or protein logged.
    var proteinMeals: ProteinMeals? = nil

    static let macroNames: [(String, Nutrient)] = [("Protein", .protein), ("Carbs", .carbs), ("Fat", .fat), ("Fibre", .fiber)]

    static func make(_ diary: FoodDiary, today: Day, units: Units = Units(), calendar: Calendar = .current) -> FoodModel {
        let totals = NutrientTotals(diary.entries.map(\.nutrients))
        let eaten = totals.total.energy ?? 0
        let goal = diary.goal?.energy
        return FoodModel(
            eaten: eaten,
            goal: goal,
            macros: macroNames.map { name, nutrient in
                Macro(name: name, eaten: totals.total[nutrient] ?? 0, goal: diary.goal?[nutrient], complete: totals.isComplete(nutrient),
                      known: totals.isComplete(nutrient) || totals.total[nutrient] != nil)
            },
            summary: summary(totals, goal: goal, allowance: diary.day == today ? diary.bank?.todayAllowance : nil, units: units),
            meals: MealSlot.allCases.map { meal($0, diary.entries) },
            bank: diary.day == today
                ? diary.bank.map { bank($0, spread: diary.spread, allToday: diary.allToday, units: units, calendar: calendar) } : nil,
            incompleteEnergy: !totals.isComplete(.energy),
            dinner: diary.day == today ? dinner(diary, totals: totals, units: units) : nil,
            burned: diary.energy?.value.map {
                BurnedModel.make($0, kilograms: diary.kilograms, profile: diary.profile, day: diary.day, eaten: totals,
                                 isToday: diary.day == today, units: units)
            },
            burnedNote: burnedNote(diary),
            learned: diary.learned.map { learned($0, goal: goal, mass: diary.mass, units: units) },
            proteinMeals: ProteinMeals.make(diary.entries, kilograms: diary.kilograms)
        )
    }

    /// "Add to breakfast".
    static func addTitle(_ slot: MealSlot) -> String {
        "Add to \(slot.title.lowercased())"
    }

    /// The heading over a meal's usual foods.
    static func usualTitle(_ slot: MealSlot) -> String {
        slot == .snack ? "Usually as a snack" : "Usually at \(slot.title.lowercased())"
    }

    /// "Copy yesterday's breakfast", or the weekday's while looking at another day.
    static func copyTitle(_ slot: MealSlot, from day: Day, today: Day, calendar: Calendar = .current, locale: Locale = .current) -> String {
        "Copy \(dayName(day, today: today, calendar: calendar, locale: locale))'s \(slot.title.lowercased())"
    }

    /// "yesterday", or the weekday's name.
    static func dayName(_ day: Day, today: Day, calendar: Calendar = .current, locale: Locale = .current) -> String {
        day == today.adding(days: -1, calendar: calendar) ? "yesterday"
            : Format.weekday(day, wide: true, calendar: calendar, locale: locale)
    }

    /// "Breakfast, lunch, snack": the meals with food, in order.
    static func mealNames(_ entries: [FoodEntry]) -> String {
        MealSlot.allCases.filter { slot in entries.contains { $0.slot == slot } }
            .map { $0.title.lowercased() }.joined(separator: ", ").capitalizedFirst
    }

    /// "Breakfast logged, 731 kcal": a one-tap save, with its calories when they are known.
    static func toast(_ what: String, _ nutrients: Nutrients, units: Units = Units()) -> String {
        nutrients.energy.map { "\(what), \(units.energyText($0)) \(units.energyName)" } ?? what
    }

    /// "2 added · 379 kcal · 13 g protein".
    static func addedLine(_ added: FoodPicker.Added, units: Units = Units()) -> String {
        var parts = ["\(added.count) added"]
        if let energy = added.nutrients.energy { parts.append("\(units.energyText(energy)) \(units.energyName)") }
        if let protein = added.nutrients.protein { parts.append("\(Format.number(protein)) g protein") }
        return parts.joined(separator: " · ")
    }

    /// "1,204 kcal and 40 g protein left today", once what was added is taken off; nil without a goal.
    static func leftLine(kcal: Double?, protein: Double?, added: Nutrients, isToday: Bool, units: Units = Units()) -> String? {
        let when = isToday ? "today" : "that day"
        let kcal = kcal.map { $0 - (added.energy ?? 0) }
        let protein = protein.map { $0 - (added.protein ?? 0) }
        let grams = protein.flatMap { $0 > 0 ? "\(Format.number($0)) g protein" : nil }
        guard let kcal else { return grams.map { "\($0) left \(when)" } }
        guard kcal >= 0 else { return "\(units.energyText(-kcal)) \(units.energyName) over the goal \(when)" }
        return ["\(units.energyText(kcal)) \(units.energyName)", grams].compactMap { $0 }.joined(separator: " and ") + " left \(when)"
    }

    /// The empty meal's button: "Add breakfast", "Add a snack".
    static func addLabel(_ slot: MealSlot) -> String {
        slot == .snack ? "Add a snack" : "Add \(slot.title.lowercased())"
    }

    /// Use the same adjusted target as the Journal and distinguish it from the base goal.
    static func summary(_ totals: NutrientTotals, goal: Double?, allowance: Double? = nil, units: Units = Units()) -> String {
        let eaten = units.energyText(totals.total.energy ?? 0)
        let name = units.energyName
        var text = goal.map { "You've eaten \(eaten) of your \(units.energyText($0)) \(name) goal." }
            ?? "You've eaten \(eaten) \(name). Tap Goal at the top to set a daily goal."
        if let goal, let allowance, abs(allowance - goal) >= 0.5 {
            text = "Eaten \(eaten) of \(units.energyText(allowance)) \(name) today. Base \(units.energyText(goal)) · Bank \(units.signedEnergy(allowance - goal)) \(name)."
        }
        if let missing = totals.missing[.energy] {
            text += missing == 1 ? " 1 item has no calories, so this is a little low." : " \(missing) items have no calories, so this is a little low."
        }
        return text
    }

    static func amount(_ value: Double, _ unit: FoodUnit) -> String {
        let number = Format.number(value, digits: value.rounded() == value ? 0 : 1)
        switch unit {
        case .gram: return "\(number) g"
        case .milliliter: return "\(number) ml"
        case .piece: return value == 1 ? "1 piece" : "\(number) pieces"
        case .portion: return value == 1 ? "1 portion" : "\(number) portions"
        }
    }

    /// A logged amount; one logged in the food's own unit reads "2 links · 142 g".
    static func amount(_ entry: FoodEntry) -> String {
        let base = amount(entry.amount, entry.unit)
        guard let measure = entry.measure, measure.amount > 0 else { return base }
        return "\(measure.count(entry.amount / measure.amount)) · \(base)"
    }

    /// The food's unit as a choice beside its own units.
    static func unitTitle(_ unit: FoodUnit) -> String {
        switch unit {
        case .gram: "Grams"
        case .milliliter: "Millilitres"
        case .piece: "Pieces"
        case .portion: "Portions"
        }
    }

    /// The unit beside a typed amount.
    /// The unit's name beside an amount, singular for exactly one.
    static func unitName(_ unit: FoodUnit, count: Double?) -> String {
        guard count == 1 else { return unitName(unit) }
        return switch unit {
        case .piece: "piece"
        case .portion: "portion"
        default: unitName(unit)
        }
    }

    static func unitName(_ unit: FoodUnit) -> String {
        switch unit {
        case .gram: "g"
        case .milliliter: "ml"
        case .piece: "pieces"
        case .portion: "portions"
        }
    }

    /// The slot's entries by time; entries sharing a group (a logged saved meal) make one line.
    static func meal(_ slot: MealSlot, _ entries: [FoodEntry]) -> Meal {
        let own = entries.filter { $0.slot == slot }.sorted { $0.eatenAt < $1.eatenAt }
        var lines: [Line] = []
        var lineEntries: [[FoodEntry]] = []
        var seen: Set<String> = []
        for entry in own {
            if entry.group.isEmpty {
                lines.append(Line(label: entry.name, sub: amount(entry), kcal: entry.nutrients.energy))
                lineEntries.append([entry])
            } else if seen.insert(entry.group).inserted {
                let items = own.filter { $0.group == entry.group }
                let known = items.compactMap(\.nutrients.energy)
                lines.append(Line(label: entry.group, sub: items.count == 1 ? "1 item" : "\(items.count) items",
                                  kcal: known.isEmpty ? nil : known.reduce(0, +)))
                lineEntries.append(items)
            }
        }
        return Meal(slot: slot, title: slot.title, kcal: own.compactMap(\.nutrients.energy).reduce(0, +), lines: lines,
                    lineEntries: lineEntries)
    }

    static func bank(_ bank: CalorieBank, spread: CalorieBank.Spread, allToday: Bool = false, units: Units = Units(),
                     calendar: Calendar) -> Bank {
        let todayGoal = bank.today?.goal ?? 0
        let end = bank.weekStart.adding(days: 6, calendar: calendar)
        let range = "\(Format.weekday(bank.weekStart, calendar: calendar)) \(bank.weekStart.day) – \(Format.weekday(end, calendar: calendar)) \(end.day)"
        let lines = Dictionary(uniqueKeysWithValues: bank.days.map { ($0.day, $0) })
        let bars = (0..<7).map { offset -> Bar in
            let day = bank.weekStart.adding(days: offset, calendar: calendar)
            let line = lines[day]
            return Bar(label: line?.isToday == true ? "Today" : Format.weekday(day, calendar: calendar), eaten: line?.eaten,
                       isToday: line?.isToday == true)
        }

        let sameGoal = abs(bank.budget - 7 * todayGoal) < 0.5 && bank.days.allSatisfy { $0.goal == todayGoal }
        var rows = [
            Row(label: "Goal for the week", sub: sameGoal ? "7 days × your \(units.energyText(todayGoal)) goal" : "Each day's goal, added up",
                value: units.energyText(bank.budget)),
            Row(label: "Eaten so far", sub: "Every day you logged, with today so far", value: units.energyText(bank.eaten)),
        ]
        let finished = bank.finished
        let saved: Row
        if let first = finished.first, let last = finished.last {
            let span = first == last ? Format.weekday(first.day, calendar: calendar)
                : "\(Format.weekday(first.day, calendar: calendar))–\(Format.weekday(last.day, calendar: calendar))"
            saved = Row(label: bank.banked < 0 ? "Over, \(span)" : "Banked, \(span)",
                        sub: bankedNote(finished, units: units, calendar: calendar),
                        value: bank.banked < 0 ? units.energyText(-bank.banked) : units.signedEnergy(bank.banked))
        } else {
            saved = Row(label: "Nothing banked yet", sub: "Eat under your goal and the rest carries to later days this week", value: "0")
        }
        let all = spread == .whole || allToday || bank.daysLeft == 1
        let share = all ? bank.banked : bank.banked / Double(bank.daysLeft)
        let how: String
        if abs(bank.banked) < 0.5 {
            how = "Your goal; nothing banked to add"
        } else if all {
            how = "Goal \(units.energyText(todayGoal)) \(bank.banked < 0 ? "− all \(units.energyText(-bank.banked)) over" : "+ all \(units.energyText(bank.banked)) banked")"
        } else {
            let part = units.energyText(abs(share))
            how = "Goal \(units.energyText(todayGoal)) \(bank.banked < 0 ? "− \(part), a share of what's over" : "+ \(part), a share of what's banked")"
        }
        let floored = bank.todayAllowance > todayGoal + share + 0.5
        let today = Row(label: "You can eat today",
                        sub: !floored ? how : abs(bank.todayAllowance - todayGoal) < 0.5
                            ? "Kept at your goal, as it's already under what your body burns at rest"
                            : "Kept at what your body burns at rest",
                        value: units.energyText(bank.todayAllowance), emphasised: true)
        let canChoose = spread == .even && bank.daysLeft > 1 && (bank.banked > 0.5 || allToday)
        if let gap = bank.maintenanceGap, let kilograms = bank.gapKilograms {
            rows.append(Row(label: gap <= 0 ? "Less than you burned" : "More than you burned",
                            sub: "Days before today, \(gapWeight(kilograms)) of body weight (estimate)",
                            value: units.energyText(abs(gap))))
        }
        return Bank(range: range, weekLeft: bank.weekLeft, banked: bank.banked, goal: todayGoal, allowance: bank.todayAllowance,
                    bars: bars, rows: rows, since: "Since \(Format.weekday(bank.weekStart, calendar: calendar))", saved: saved,
                    today: today, choice: canChoose ? Bank.Choice(daysLeft: bank.daysLeft, allToday: allToday) : nil)
    }

    /// "about 0.2 kg", or "under 0.1 kg" when it would round to nothing.
    static func gapWeight(_ kilograms: Double, locale: Locale = .current) -> String {
        abs(kilograms) < 0.05 ? "under \(Format.number(0.1, digits: 1, locale: locale)) kg"
            : "about \(Format.number(abs(kilograms), digits: 1, locale: locale)) kg"
    }

    /// "Under goal on 5 days, 310 over on Thu".
    static func bankedNote(_ finished: [CalorieBank.DayLine], units: Units = Units(), calendar: Calendar) -> String {
        let over = finished.filter { ($0.eaten ?? 0) > $0.goal }
        let under = finished.count - over.count
        var parts: [String] = []
        if under > 0 { parts.append(under == 1 ? "Under goal on 1 day" : "Under goal on \(under) days") }
        if over.count == 1, let day = over.first, let eaten = day.eaten {
            parts.append("\(units.energyText(eaten - day.goal)) over on \(Format.weekday(day.day, calendar: calendar))")
        } else if over.count > 1 {
            parts.append("over on \(over.count) days")
        }
        let text = parts.joined(separator: ", ")
        return text.prefix(1).uppercased() + text.dropFirst()
    }

    /// Saved meals that close today's protein gap and fit the calories left, while dinner is empty.
    static func dinner(_ diary: FoodDiary, totals: NutrientTotals, units: Units = Units()) -> Dinner? {
        guard !diary.entries.contains(where: { $0.slot == .dinner }),
              totals.isComplete(.energy), let proteinGoal = diary.goal?.protein, let energyGoal = diary.bank?.todayAllowance ?? diary.goal?.energy else { return nil }
        let protein = proteinGoal - (totals.total.protein ?? 0)
        let kcal = energyGoal - (totals.total.energy ?? 0)
        guard protein > 0, kcal > 0 else { return nil }
        let options = diary.meals
            .filter { ($0.nutrients.energy ?? .infinity) <= kcal && $0.nutrients.protein != nil }
            .sorted { abs(($0.nutrients.protein ?? 0) - protein) < abs(($1.nutrients.protein ?? 0) - protein) }
            .prefix(2)
            .map { meal in
                Dinner.Option(label: meal.name, sub: "Saved meal · \(Format.number(meal.nutrients.protein ?? 0)) g protein",
                              value: units.energyText(meal.nutrients.energy ?? 0), meal: meal.meal)
            }
        return options.isEmpty ? nil : Dinner(protein: protein, kcal: kcal, options: Array(options))
    }

    /// The learned number to the nearest 10, its likely range, and the weekly change the goal leads to.
    static func learned(_ learned: LearnedMaintenance, goal: Double?, mass: MassUnit, units: Units = Units(), locale: Locale = .current) -> Learned {
        func text(_ kilocalories: Double) -> String {
            Format.number((units.energy.value(fromKilocalories: kilocalories) / 10).rounded() * 10, locale: locale)
        }
        let expected = goal.map { (goal: Double) -> String in
            let perWeek = mass.value(fromKilograms: learned.perWeek(eating: goal))
            let start = "At your goal of \(units.energyText(goal, locale: locale))"
            if abs(perWeek) < 0.05 { return "\(start) expect your weight to hold steady." }
            return "\(start) expect about \(Format.signed(perWeek, digits: 1, locale: locale)) \(mass.rawValue) a week."
        }
        return Learned(value: text(learned.daily), source: "Learned from your food log and weight, last \(learned.days) days",
                       range: "Likely between \(text(learned.daily - learned.margin)) and \(text(learned.daily + learned.margin)).", goal: expected)
    }

    /// Why the calories burned aren't shown; nil when they are.
    static func burnedNote(_ diary: FoodDiary) -> String? {
        guard case .waiting(let waiting) = diary.energy else { return nil }
        return "The calories you burn aren't shown yet. \(waiting.text)."
    }
}
