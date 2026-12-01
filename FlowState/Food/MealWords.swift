import Foundation

/// The words and numbers of a typed meal: where one food ends and the next begins, and how much of
/// each. It knows no foods. Pure.
enum MealWords {
    enum Amount: Equatable {
        /// A weight or volume, in grams or millilitres.
        case measured(Double)
        /// A number of pieces or servings. `named` when a word such as "slices" said so.
        case count(Double, named: Bool)
    }

    /// One food as it was typed.
    struct Part: Equatable {
        /// What was typed, spaces tidied.
        let text: String
        /// What was typed for the food alone, without its amount.
        let name: String
        let words: [String]
        let amount: Amount?
        /// The number comes first, so it can't be part of a name such as "Yogurt 2%".
        let startsWithAmount: Bool
    }

    private enum Token: Equatable {
        case word(String)
        /// `fraction` adds to the number before it ("1 ½"); `article` is "a" or "an".
        case number(Double, fraction: Bool, article: Bool)
        case measured(Double)
        case serving(String)
        case of
    }

    /// Splits at commas, semicolons, plus signs and new lines. A comma between two digits is a decimal mark.
    static func pieces(_ text: String) -> [String] {
        var pieces: [String] = []
        var current = ""
        let characters = Array(text)
        for (index, character) in characters.enumerated() {
            let isDecimal = character == "," && index > 0 && index + 1 < characters.count
                && characters[index - 1].isNumber && characters[index + 1].isNumber
            if ",;+\n".contains(character), !isDecimal {
                pieces.append(current)
                current = ""
            } else {
                current.append(character)
            }
        }
        return (pieces + [current]).map(tidy).filter { !$0.isEmpty }
    }

    /// Whether the text holds one of the marks that always separate foods.
    static func hasSeparator(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        return pieces(trimmed).count > 1 || trimmed.last.map { ",;+\n".contains($0) } == true
    }

    /// Splits at "and", "with" and "plus", except in "one and a half".
    static func linked(_ text: String) -> [String] {
        var parts: [[String]] = [[]]
        for word in halves(text).split(separator: " ").map(String.init) {
            if ["and", "with", "plus", "&"].contains(word.lowercased()) { parts.append([]) } else { parts[parts.count - 1].append(word) }
        }
        return parts.map { $0.joined(separator: " ") }.filter { !$0.isEmpty }
    }

    /// The foods in one stretch of text: a second amount, or words after a food that has one, starts the next.
    static func parts(_ text: String) -> [Part] {
        var parts: [Part] = []
        var build = Build()
        func finish() {
            if let part = build.part { parts.append(part) }
            build = Build()
        }
        let sources = halves(text).split(whereSeparator: \.isWhitespace).map(String.init)
        var tokens: [(token: Token, source: String)] = []
        for (index, source) in sources.enumerated() {
            tokens += read(source, next: index + 1 < sources.count ? sources[index + 1] : nil)
        }
        tokens = merged(tokens)
        func leadsToFood(_ index: Int) -> Bool {
            tokens.dropFirst(index + 1).contains { $0.token != Token.of }
        }
        for (index, entry) in tokens.enumerated() {
            let next = index + 1 < tokens.count ? tokens[index + 1].token : nil
            switch entry.token {
            case .word(let word):
                if build.amountEnds { finish() }
                build.add(MealSentence.words(word), entry.source)
            case .of:
                build.add([], entry.source)
            case .serving(let word):
                // A serving word counts only straight after a number and before a food: "2 slices toast".
                if build.words.isEmpty, case .count(let value, _)? = build.amount, leadsToFood(index) {
                    build.amount = .count(value, named: true)
                    build.add([], entry.source)
                } else {
                    if build.amountEnds { finish() }
                    build.add(MealSentence.words(word), entry.source)
                }
            case .measured(let value):
                if build.amount != nil || (!build.words.isEmpty && next == Token.of) { finish() }
                build.amountEnds = !build.words.isEmpty
                build.amount = .measured(value)
                build.startsWithAmount = build.words.isEmpty
                build.add([], entry.source)
            case .number(let value, _, let article):
                if article, next == nil {
                    build.add(MealSentence.words(entry.source), entry.source)
                    continue
                }
                if build.amount != nil || (!build.words.isEmpty && next != nil) { finish() }
                build.amountEnds = !build.words.isEmpty
                build.amount = .count(value, named: false)
                build.startsWithAmount = build.words.isEmpty
                build.add([], entry.source)
            }
        }
        finish()
        return parts
    }

    private struct Build {
        var words: [String] = []
        var names: [String] = []
        var sources: [String] = []
        var amount: Amount?
        var startsWithAmount = false
        /// The amount came after the food's words, so another word belongs to the next food.
        var amountEnds = false

        mutating func add(_ more: [String], _ source: String) {
            words += more
            if !more.isEmpty { names.append(source) }
            sources.append(source)
        }

        /// Nil without a food: "I had" in "I had a banana".
        var part: Part? {
            let wanted = words.filter { !MealWords.filler.contains($0) }
            guard !wanted.isEmpty else { return nil }
            let named = names.filter { name in !MealSentence.words(name).allSatisfy(MealWords.filler.contains) }
            return Part(text: sources.joined(separator: " "), name: named.joined(separator: " "), words: wanted, amount: amount,
                        startsWithAmount: startsWithAmount)
        }
    }

    // MARK: Tokens

    /// Words that carry no food.
    private static let filler: Set<String> = ["usual", "some", "my", "the", "i", "ive", "had", "ate", "just", "log", "add"]

    private static let numbers: [String: Double] = [
        "one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7, "eight": 8, "nine": 9, "ten": 10,
        "couple": 2, "dozen": 12, "half": 0.5, "quarter": 0.25,
    ]

    private static let fractions: [Character: Double] = ["½": 0.5, "¼": 0.25, "¾": 0.75, "⅓": 1.0 / 3, "⅔": 2.0 / 3]

    private static let measures: [String: Double] = [
        "g": 1, "gr": 1, "gm": 1, "gram": 1, "grams": 1, "gramme": 1, "grammes": 1, "kg": 1000, "kilo": 1000, "kilos": 1000,
        "ml": 1, "millilitre": 1, "millilitres": 1, "milliliter": 1, "milliliters": 1,
        "l": 1000, "litre": 1000, "litres": 1000, "liter": 1000, "liters": 1000,
        "oz": 28.35, "ounce": 28.35, "ounces": 28.35, "lb": 453.6, "lbs": 453.6, "pound": 453.6, "pounds": 453.6,
    ]

    private static let servings: Set<String> = [
        "slice", "slices", "scoop", "scoops", "piece", "pieces", "glass", "glasses", "spoon", "spoons", "portion", "portions",
        "serving", "servings", "bowl", "bowls", "x",
    ]

    /// One typed word as numbers, units and words: "80g" is an amount, "2x" a number of servings.
    private static func read(_ source: String, next: String?) -> [(token: Token, source: String)] {
        var lower = source.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: "!?:()\"“”"))
        while lower.hasSuffix(".") { lower.removeLast() }
        guard !lower.isEmpty else { return [] }
        if lower == "of" { return [(.of, source)] }
        if ["a", "an"].contains(lower) { return [(.number(1, fraction: false, article: true), source)] }
        if let value = numbers[lower] { return [(.number(value, fraction: false, article: false), source)] }
        if measures[lower] != nil || servings.contains(lower) { return [(.serving(lower), source)] }
        let head = String(lower.prefix { $0.isNumber || ".,/".contains($0) })
        let tail = String(lower.dropFirst(head.count))
        guard let value = number(head) else { return [(.word(lower), source)] }
        let isFraction = head.contains("/") || head.allSatisfy { fractions[$0] != nil }
        if tail.isEmpty { return [(.number(value, fraction: isFraction, article: false), source)] }
        if let grams = measures[tail] { return [(.measured(value * grams), source)] }
        if tail == "x" { return [(.number(value, fraction: isFraction, article: false), source)] }
        return [(.word(lower), source)]
    }

    /// Numbers joined with what follows them: "1 ½" adds, "half a" multiplies, "80 grams" is a weight.
    private static func merged(_ tokens: [(token: Token, source: String)]) -> [(token: Token, source: String)] {
        var result: [(token: Token, source: String)] = []
        for entry in tokens {
            guard let last = result.last, case .number(let value, _, let article) = last.token else {
                result.append(plainMeasure(entry))
                continue
            }
            let source = "\(last.source) \(entry.source)"
            switch entry.token {
            case .number(let more, let fraction, let another):
                // "half a" and "a couple" multiply; "2 80" is two numbers.
                let joins = fraction || article || another || value < 1 || entry.source.lowercased() == "dozen"
                guard joins else {
                    result.append(entry)
                    continue
                }
                result[result.count - 1] = (.number(fraction && !article ? value + more : value * more, fraction: false, article: article && another), source)
            case .serving(let word) where measures[word] != nil:
                result[result.count - 1] = (.measured(value * (measures[word] ?? 1)), source)
            default:
                result.append(entry)
            }
        }
        return result
    }

    /// A unit with no number before it is a plain word.
    private static func plainMeasure(_ entry: (token: Token, source: String)) -> (token: Token, source: String) {
        if case .serving(let word) = entry.token, measures[word] != nil { return (.word(word), entry.source) }
        return entry
    }

    /// "80", "1.5", "1,5", "1/2", "½" or "1½".
    static func number(_ text: String) -> Double? {
        guard !text.isEmpty else { return nil }
        if let last = text.last, let fraction = fractions[last] {
            let whole = String(text.dropLast())
            if whole.isEmpty { return fraction }
            return number(whole).map { $0 + fraction }
        }
        let sides = text.split(separator: "/", omittingEmptySubsequences: false)
        if sides.count == 2 {
            guard let top = number(String(sides[0])), let bottom = number(String(sides[1])), bottom > 0 else { return nil }
            return top / bottom
        }
        guard let value = Double(text.replacingOccurrences(of: ",", with: ".")), value.isFinite, value > 0 else { return nil }
        return value
    }

    /// "two and a half" as "two ½".
    private static func halves(_ text: String) -> String {
        text.replacingOccurrences(of: " and a half", with: " ½", options: .caseInsensitive)
    }

    private static func tidy(_ text: String) -> String {
        text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }
}
