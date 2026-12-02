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
    /// nil when the store couldn't be read.
    let maintenance: ScoreOutcome<Maintenance>?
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

    static func empty(_ day: Day) -> FoodDiary {
        FoodDiary(day: day, entries: [], goal: nil, maintenance: nil, kilograms: nil, profile: Profile(), bank: nil,
                  spread: .even, meals: [])
    }
}

/// Everything the Food page shows for one day, computed without SwiftUI.
struct FoodModel: Equatable {
    struct Macro: Equatable {
        let name: String
        let eaten: Double
        let goal: Double?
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
        let range: String
        let weekLeft: Double
        let banked: Double
        let goal: Double
        let allowance: Double
        let bars: [Bar]
        let rows: [Row]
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
    let dinner: Dinner?
    let maintenance: [Row]
    let maintenanceNote: String?
    let learned: Learned?
    /// The folded formula's name: "Today by formula".
    let formulaTitle: String

    static let macroNames: [(String, Nutrient)] = [("Protein", .protein), ("Carbs", .carbs), ("Fat", .fat), ("Fibre", .fiber)]

    static func make(_ diary: FoodDiary, today: Day, units: Units = Units(), calendar: Calendar = .current) -> FoodModel {
        let totals = NutrientTotals(diary.entries.map(\.nutrients))
        let eaten = totals.total.energy ?? 0
        let goal = diary.goal?.energy
        return FoodModel(
            eaten: eaten,
            goal: goal,
            macros: macroNames.map { name, nutrient in
                Macro(name: name, eaten: totals.total[nutrient] ?? 0, goal: diary.goal?[nutrient])
            },
            summary: summary(totals, goal: goal, units: units),
            meals: MealSlot.allCases.map { meal($0, diary.entries) },
            bank: diary.day == today ? diary.bank.map { bank($0, spread: diary.spread, units: units, calendar: calendar) } : nil,
            dinner: diary.day == today ? dinner(diary, totals: totals, units: units) : nil,
            maintenance: maintenance(diary, isToday: diary.day == today, units: units, calendar: calendar),
            maintenanceNote: maintenanceNote(diary),
            learned: diary.learned.map { learned($0, goal: goal, mass: diary.mass, units: units) },
            formulaTitle: diary.day == today ? "Today by formula" : "That day by formula"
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

    /// "+750 saved", "310 over".
    static func bankText(_ banked: Double, units: Units = Units()) -> String {
        banked < 0 ? "\(units.energyText(-banked)) over" : "\(units.signedEnergy(banked)) saved"
    }

    static func summary(_ totals: NutrientTotals, goal: Double?, units: Units = Units()) -> String {
        let eaten = units.energyText(totals.total.energy ?? 0)
        let name = units.energyName
        var text = goal.map { "You've eaten \(eaten) of your \(units.energyText($0)) \(name) goal." }
            ?? "You've eaten \(eaten) \(name). Tap Goal at the top to set a daily goal."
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

    /// The unit beside a typed amount.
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
                lines.append(Line(label: entry.name, sub: amount(entry.amount, entry.unit), kcal: entry.nutrients.energy))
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

    static func bank(_ bank: CalorieBank, spread: CalorieBank.Spread, units: Units = Units(), calendar: Calendar) -> Bank {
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
        if let first = finished.first, let last = finished.last {
            let span = first == last ? Format.weekday(first.day, calendar: calendar)
                : "\(Format.weekday(first.day, calendar: calendar))–\(Format.weekday(last.day, calendar: calendar))"
            rows.append(Row(label: bank.banked < 0 ? "Over, \(span)" : "Saved, \(span)",
                            sub: bankedNote(finished, units: units, calendar: calendar),
                            value: bank.banked < 0 ? units.energyText(-bank.banked) : units.signedEnergy(bank.banked)))
        } else {
            rows.append(Row(label: "Nothing saved yet", sub: "Eat under your goal and the rest carries into the week", value: "0"))
        }
        let share = spread == .even ? bank.banked / Double(bank.daysLeft) : bank.banked
        let floored = bank.todayAllowance > todayGoal + share + 0.5
        let saved = spread == .even && bank.daysLeft > 1 ? "a share of what's saved" : "what's saved"
        let repaid = spread == .even && bank.daysLeft > 1 ? "a share of what's over" : "what's over"
        let how = bank.banked < 0 ? "− \(repaid)" : "+ \(saved)"
        rows.append(Row(label: "You can eat today",
                        sub: floored ? "Kept at what your body burns at rest" : "Goal \(units.energyText(todayGoal)) \(how)",
                        value: units.energyText(bank.todayAllowance), emphasised: true))
        if let gap = bank.maintenanceGap, let kilograms = bank.gapKilograms {
            rows.append(Row(label: gap <= 0 ? "Less than you burned" : "More than you burned",
                            sub: "Days before today, about \(Format.number(abs(kilograms), digits: 1)) kg of body weight (estimate)",
                            value: units.energyText(abs(gap))))
        }
        return Bank(range: range, weekLeft: bank.weekLeft, banked: bank.banked, goal: todayGoal, allowance: bank.todayAllowance,
                    bars: bars, rows: rows)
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
              let proteinGoal = diary.goal?.protein, let energyGoal = diary.goal?.energy else { return nil }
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

    static func maintenance(_ diary: FoodDiary, isToday: Bool, units: Units = Units(), calendar: Calendar) -> [Row] {
        guard case .ready(let estimate) = diary.maintenance else { return [] }
        var body: [String] = []
        if let kilograms = diary.kilograms { body.append("\(Format.number(kilograms, digits: 1)) kg, 7-day average") }
        if let height = diary.profile.heightCentimeters { body.append("\(Format.number(height)) cm") }
        if let age = diary.profile.age(on: diary.day) { body.append("\(age)") }
        var rows = [
            Row(label: "At rest", sub: body.joined(separator: " · "), value: units.energyText(estimate.bmr)),
            Row(label: "Walking", sub: estimate.walkingKilometres.map {
                "\(units.distanceText($0 * 1_000, digits: 1)) \(units.distanceName) outside runs"
            } ?? "No distance in Health",
                value: units.energyText(estimate.walking)),
            Row(label: "Running", sub: estimate.runKilometres > 0
                ? "\(units.distanceText(estimate.runKilometres * 1_000, digits: 1)) \(units.distanceName) run, with its climb" : "No runs",
                value: units.energyText(estimate.running)),
            Row(label: "Digesting food", sub: isToday ? "From food logged so far" : "From the food logged", value: units.energyText(estimate.digestion)),
            Row(label: "Total", sub: diary.goal?.energy.map { "An estimate; your goal stays \(units.energyText($0))" } ?? "An estimate",
                value: units.energyText(estimate.total), emphasised: true),
        ]
        if let apple = estimate.appleEnergy {
            rows.append(Row(label: "Apple's figure", sub: "To compare; not added in", value: units.energyText(apple)))
        }
        if let other = estimate.otherWorkoutEnergy {
            rows.append(Row(label: "Lifting and other workouts", sub: "Apple's figure; not added in", value: units.energyText(other)))
        }
        return rows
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
    static func maintenanceNote(_ diary: FoodDiary) -> String? {
        guard case .waiting(let waiting) = diary.maintenance else { return nil }
        return "The calories you burn aren't shown yet. \(waiting.text)."
    }
}
