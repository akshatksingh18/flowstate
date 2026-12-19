import Foundation

/// A meal typed or said as one sentence, read against your own foods and saved meals: "80 g oats,
/// yogurt, a banana". Nothing is guessed: a word that matches no food stays a question. Pure.
enum MealSentence {
    /// How an amount was settled when the sentence didn't give one that fits.
    enum Note: Equatable {
        case lastTime
        case serving
        /// A weight was typed for a food counted in pieces.
        case counted
    }

    enum Found: Equatable {
        case food(Food, amount: Double, note: Note?)
        case meal(FoodPicker.Meal, times: Double)
    }

    /// What you changed about one part of the sentence, kept by its text while the sheet is open.
    struct Answer: Codable, Equatable {
        var foodID: UUID?
        var mealID: UUID?
        var amount: Double?
        var leftOut = false
    }

    struct Item: Equatable, Identifiable {
        /// Its place and its text.
        let id: String
        /// As it was typed.
        let text: String
        /// What was typed for the food alone, shown in quotes.
        let name: String
        /// What an answer is remembered under.
        let key: String
        let found: Found?
        /// Foods it might be: the closest first.
        let options: [Food]

        var nutrients: Nutrients? {
            switch found {
            case .food(let food, let amount, _): food.nutrients(amount: amount)
            case .meal(let meal, let times): meal.nutrients.scaled(by: times)
            case nil: nil
            }
        }

        /// The food's name says something else than what was typed.
        var isRenamed: Bool {
            guard case .food(let food, _, _) = found else { return false }
            return !MealSentence.matches(MealSentence.words(name), food)
        }
    }

    struct Reading: Equatable {
        let items: [Item]
        /// The meal it named ("for breakfast").
        let slot: MealSlot?

        var isReady: Bool { !items.isEmpty && items.allSatisfy { $0.found != nil } }
        var question: Item? { items.first { $0.found == nil } }
        var total: Nutrients { NutrientTotals(items.compactMap(\.nutrients)).total }
    }

    /// The sentence read against `choices`; nil when it is a plain search: no separator, no amount,
    /// and nothing linked by "and" or "with". `always` reads even one bare name as a food.
    static func read(_ text: String, _ choices: FoodPicker.Choices, answers: [String: Answer] = [:], always: Bool = false) -> Reading? {
        let (body, slot) = mealNamed(text)
        var parts: [MealWords.Part] = []
        var isMeal = always || slot != nil || MealWords.hasSeparator(body)
        var isLinked = false
        for piece in MealWords.pieces(body) {
            if let whole = wholeName(piece, choices) {
                parts.append(whole)
                continue
            }
            let linked = MealWords.linked(piece)
            if linked.count > 1 { isLinked = true }
            for text in linked {
                if let whole = wholeName(text, choices) {
                    parts.append(whole)
                } else {
                    parts += MealWords.parts(text)
                }
            }
        }
        if parts.contains(where: { $0.amount != nil }) { isMeal = true }
        guard isMeal || isLinked, !parts.isEmpty else { return nil }
        var items: [Item] = []
        for (index, part) in parts.enumerated() {
            let id = "\(index) \(part.text)"
            let answer = answers[id]
            if answer?.leftOut == true { continue }
            items.append(item(id, part, choices, answer: answer))
        }
        // Words linked by "and" alone may still be one name being searched for.
        guard isMeal || items.allSatisfy({ $0.found != nil }) else { return nil }
        return Reading(items: items, slot: slot)
    }

    private static func item(_ id: String, _ part: MealWords.Part, _ choices: FoodPicker.Choices, answer: Answer?) -> Item {
        let words = part.words
        let resolved: Match?
        if let id = answer?.foodID {
            resolved = choices.foods.first { $0.id == id }.map { .food($0) }
        } else if let id = answer?.mealID {
            resolved = choices.meals.first { $0.meal.id == id }.map { .meal($0) }
        } else {
            resolved = match(words, choices)
        }
        let found = resolved.map { match -> Found in
            switch match {
            case .food(let food):
                if let amount = answer?.amount { return .food(food, amount: amount, note: nil) }
                let settled = amount(part.amount, of: food, last: choices.lastAmounts[food.id])
                return .food(food, amount: settled.amount, note: settled.note)
            case .meal(let meal):
                if let times = answer?.amount { return .meal(meal, times: times) }
                if case .count(let times, _)? = part.amount { return .meal(meal, times: times) }
                return .meal(meal, times: 1)
            }
        }
        return Item(id: id, text: part.text, name: part.name, key: key(words), found: found, options: options(words, choices))
    }

    /// A piece that is, whole, the name of a food or a meal ("Salmon and rice", "Yogurt 2%"), with or
    /// without an amount before it.
    private static func wholeName(_ text: String, _ choices: FoodPicker.Choices) -> MealWords.Part? {
        let raw = words(text)
        let isLinked = MealWords.linked(text).count > 1
        let parts = MealWords.parts(text)
        if let first = parts.first, first.startsWithAmount {
            return isLinked && parts.count == 1 && match(first.words, choices) != nil ? first : nil
        }
        let hasNumber = raw.contains { $0.contains(where: \.isNumber) }
        guard hasNumber || isLinked, match(raw, choices) != nil else { return nil }
        return MealWords.Part(text: text, name: text, words: raw, amount: nil, startsWithAmount: false)
    }

    // MARK: Matching

    private enum Match {
        case food(Food)
        case meal(FoodPicker.Meal)
    }

    /// The food you said the word means, else the food whose name has every word, else the saved meal.
    /// The whole name comes first (a meal's too), then a food logged lately, then the shortest name.
    private static func match(_ words: [String], _ choices: FoodPicker.Choices) -> Match? {
        guard !words.isEmpty else { return nil }
        let key = key(words)
        if let known = choices.words.last(where: { $0.word == key }), let food = choices.foods.first(where: { $0.id == known.foodID }) {
            return .food(food)
        }
        let foods = choices.foods.filter { matches(words, $0) }
        if let whole = foods.first(where: { self.words($0.name) == words }) { return .food(whole) }
        let meals = choices.meals.filter { matches(words, $0.meal.name) }
        if let whole = meals.first(where: { self.words($0.meal.name) == words }) { return .meal(whole) }
        let lately = foods.filter { choices.lastAmounts[$0.id] != nil }
        if let food = shortest(lately.isEmpty ? foods : lately, name: \.name) { return .food(food) }
        return shortest(meals, name: \.meal.name).map { .meal($0) }
    }

    private static func shortest<Value>(_ values: [Value], name: (Value) -> String) -> Value? {
        values.min { name($0).count == name($1).count ? name($0) < name($1) : name($0).count < name($1).count }
    }

    static func matches(_ words: [String], _ food: Food) -> Bool {
        matches(words, "\(food.name) \(food.brand)")
    }

    private static func matches(_ words: [String], _ name: String) -> Bool {
        let named = self.words(name)
        return !words.isEmpty && words.allSatisfy { word in named.contains { $0.hasPrefix(word) } }
    }

    static let optionLimit = 3

    /// Foods sharing a word with what was typed.
    private static func options(_ words: [String], _ choices: FoodPicker.Choices) -> [Food] {
        let close = choices.foods.filter { food in
            let named = self.words(food.name)
            return words.contains { word in named.contains { $0.hasPrefix(word) || word.hasPrefix($0) } }
        }
        return Array(close.prefix(optionLimit))
    }

    // MARK: Amounts

    /// A number this large for a food weighed in grams means grams: "rice 150".
    static let leastBareGrams = 10.0

    static func amount(_ typed: MealWords.Amount?, of food: Food, last: Double?) -> (amount: Double, note: Note?) {
        let usual: (amount: Double, note: Note?) = last.map { ($0, .lastTime) } ?? (FoodPicker.defaultAmount(food, last: nil), .serving)
        let weighed = food.unit == .gram || food.unit == .milliliter
        switch typed {
        case nil: return usual
        case .measured(let value): return weighed ? (value, nil) : (usual.amount, .counted)
        case .count(let value, let named):
            if !weighed { return (value, nil) }
            if !named, value >= leastBareGrams { return (value, nil) }
            return (value * FoodPicker.defaultAmount(food, last: food.servingAmount == nil ? last : nil), nil)
        }
    }

    // MARK: Words

    /// Lowercase words without accents or marks, plurals cut to one form.
    static func words(_ text: String) -> [String] {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
            .split { !($0.isLetter || $0.isNumber || $0 == "%" || $0 == "'" || $0 == "’") }
            .map { plain(String($0)) }
            .filter { !$0.isEmpty }
    }

    static func plain(_ word: String) -> String {
        var word = word.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil).filter { $0 != "'" && $0 != "’" }
        if word.count > 4, word.hasSuffix("ies") {
            word = "\(word.dropLast(3))y"
        } else if word.count > 4, word.hasSuffix("oes") {
            word.removeLast(2)
        } else if word.count > 3, word.hasSuffix("s"), !word.hasSuffix("ss") {
            word.removeLast()
        }
        return word
    }

    static func key(_ words: [String]) -> String { words.joined(separator: " ") }

    /// The sentence without "for breakfast" at its end, and the meal that named.
    private static func mealNamed(_ text: String) -> (String, MealSlot?) {
        let trimmed = text.trimmingCharacters(in: CharacterSet(charactersIn: " .!\n"))
        for slot in MealSlot.allCases {
            for ending in [" for \(slot.rawValue)", " for a \(slot.rawValue)"] where trimmed.lowercased().hasSuffix(ending) {
                return (String(trimmed.dropLast(ending.count)), slot)
            }
        }
        return (text, nil)
    }
}
