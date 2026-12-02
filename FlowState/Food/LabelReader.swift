import Foundation

/// What a nutrition label says, as the camera read it, for you to check before saving. Pure.
struct LabelReading: Equatable {
    /// How the numbers relate to the label.
    enum Basis: Equatable {
        /// The label's per 100 g or 100 ml column.
        case per100
        /// Per serving, turned into per 100 with the serving's printed weight.
        case fromServing
        /// Per serving, with no weight printed: saved per piece.
        case perServing
    }

    /// Per `unit.baseAmount`.
    var nutrients: Nutrients
    var unit: FoodUnit
    /// The serving's grams or millilitres, when the label prints them.
    var servingAmount: Double?
    var basis: Basis

    /// The form's note on where the numbers came from.
    var note: String {
        let check = "Check each number against the label before saving; anything it couldn't read is blank."
        let unitName = unit == .milliliter ? "ml" : "g"
        switch basis {
        case .per100:
            return "Read on this iPhone from the label's per 100 \(unitName) column. \(check)"
        case .fromServing:
            let size = servingAmount.map { "\(LabelReader.text($0)) \(unitName)" } ?? "a serving"
            return "The label gives values per serving of \(size); they're shown per 100 \(unitName). \(check)"
        case .perServing:
            return "The label gives values per serving without its weight, so the food is saved per serving. \(check)"
        }
    }
}

/// Reads energy, protein, carbs, fat and fibre from a nutrition label's lines of text: European
/// tables (kJ and kcal, per 100 g and per serving columns) and US Nutrition Facts (per serving,
/// with % Daily Value). Pure.
enum LabelReader {
    /// A piece of text the camera found: its left edge, vertical centre and height on the screen.
    struct Piece: Equatable {
        let text: String
        let x: Double
        let y: Double
        let height: Double
    }

    /// The pieces joined into the label's rows, top to bottom and left to right within a row.
    static func rows(_ pieces: [Piece]) -> [String] {
        var rows: [[Piece]] = []
        for piece in pieces.sorted(by: { $0.y < $1.y }) {
            if let first = rows.last?.first, abs(piece.y - first.y) < max(piece.height, first.height) * 0.5 {
                rows[rows.count - 1].append(piece)
            } else {
                rows.append([piece])
            }
        }
        return rows.map { $0.sorted { $0.x < $1.x }.map(\.text).joined(separator: " ") }
    }

    /// The label's numbers; nil when no nutrient could be read.
    static func read(_ lines: [String]) -> LabelReading? {
        let lines = lines.map(clean).filter { !$0.isEmpty }
        let text = lines.joined(separator: "\n")
        let has100 = has(text, #"100\s*(g|ml)\b"#)
        let column = has100 ? per100Column(lines) : 0
        var found = Nutrients()
        found.energy = energy(lines, column)
        found.protein = grams(lines, column, ["protein"], notAfter: [])
        found.carbs = grams(lines, column, ["carbohydrate", "carbs"], notAfter: ["of which"])
        found.fat = grams(lines, column, ["fat"], notAfter: ["saturated", "trans", "unsaturated", "mono", "poly", "from", "of which"])
        found.fiber = grams(lines, column, ["fibre", "fiber"], notAfter: ["soluble"])
        guard found != Nutrients() else { return nil }

        let printed = serving(lines)
        if has100 {
            return LabelReading(nutrients: found, unit: has(text, #"100\s*ml\b"#) ? .milliliter : .gram,
                                servingAmount: printed?.amount, basis: .per100)
        }
        if let printed {
            let scale = 100 / printed.amount
            var per100 = Nutrients()
            for nutrient in Nutrient.allCases {
                per100[nutrient] = found[nutrient].map { round($0 * scale, nutrient) }
            }
            return LabelReading(nutrients: per100, unit: printed.isLiquid ? .milliliter : .gram, servingAmount: printed.amount,
                                basis: .fromServing)
        }
        return LabelReading(nutrients: found, unit: .piece, servingAmount: nil, basis: .perServing)
    }

    /// A number as the form shows it: whole, or with one decimal.
    static func text(_ value: Double) -> String {
        value == value.rounded() ? String(Int(value)) : String(format: "%.1f", value)
    }

    // MARK: Reading

    /// Lower case, decimal commas as points, and the camera's "Og" for "0g" mended.
    private static func clean(_ line: String) -> String {
        var line = line.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        line = replace(line, #"(\d),(\d{1,2})(?!\d)"#, "$1.$2")
        line = replace(line, #"(?<![a-z])o(?=\s*(g|mg|kcal|kj)\b)"#, "0")
        return line
    }

    /// 1 when the label lists its per serving column before its per 100 column.
    private static func per100Column(_ lines: [String]) -> Int {
        for line in lines {
            guard let hundred = line.range(of: #"100\s*(g|ml)\b"#, options: .regularExpression),
                  let serving = line.range(of: #"serving|portion|pack\b"#, options: .regularExpression) else { continue }
            return serving.lowerBound < hundred.lowerBound ? 1 : 0
        }
        return 0
    }

    /// Kilocalories: the kcal figure, else kJ turned into kcal, else a US label's Calories.
    private static func energy(_ lines: [String], _ column: Int) -> Double? {
        for (unit, perKcal) in [("kcal", 1.0), ("kj", 4.184)] {
            for line in lines where line.contains(unit) {
                var values = numbers(line, before: #"\s*"# + unit)
                // "kcal 370 111": the unit printed before its numbers.
                if values.isEmpty, let range = line.range(of: unit) {
                    values = numbers(String(line[range.upperBound...]), before: #"(?!\s*%)(?![\d.])(?!\s*k)"#)
                }
                if let value = pick(values, column) { return (value / perKcal).rounded() }
            }
        }
        for line in lines where line.contains("calories") && !line.contains("from fat") {
            guard let range = line.range(of: "calories") else { continue }
            let values = numbers(String(line[range.upperBound...]), before: #"(?!\s*%)(?![\d.])"#)
            if let value = values.first { return value.rounded() }
        }
        return nil
    }

    /// Grams on the first row named by one of `names`, unless a word in `notAfter` comes before the name.
    private static func grams(_ lines: [String], _ column: Int, _ names: [String], notAfter: [String]) -> Double? {
        for line in lines {
            for name in names {
                guard let range = line.range(of: name) else { continue }
                let before = line[..<range.lowerBound]
                if notAfter.contains(where: { before.contains($0) }) { continue }
                let after = String(line[range.upperBound...])
                if name == "fat", after.hasPrefix("ty") { continue }
                let values = numbers(after, before: #"\s*(?:g\b|mg\b)?(?!\s*%)(?![\d.])"#, milligrams: true)
                if let value = pick(values, column) { return (value * 10).rounded() / 10 }
            }
        }
        return nil
    }

    /// The serving's printed weight: "Serving size 2/3 cup (55g)", "per serving (30 g)", "1 portion = 40 g".
    private static func serving(_ lines: [String]) -> (amount: Double, isLiquid: Bool)? {
        for line in lines {
            guard let word = line.range(of: #"serving|portion"#, options: .regularExpression),
                  let match = line[word.upperBound...].range(of: #"\d+(?:\.\d+)?\s*(g|ml)\b"#, options: .regularExpression)
            else { continue }
            let found = String(line[match])
            guard let amount = Double(found.prefix { $0.isNumber || $0 == "." }), amount > 0, amount < 2_000 else { continue }
            return (amount, found.hasSuffix("ml"))
        }
        return nil
    }

    // MARK: Numbers

    /// The numbers in `text` followed by `unit`, in order; mg turned into g when `milligrams`.
    private static func numbers(_ text: String, before unit: String, milligrams: Bool = false) -> [Double] {
        let pattern = #"<?\s*(\d+(?:\.\d+)?)"# + "(?=\(unit))" + (milligrams ? #"(\s*mg\b)?"# : "")
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
        let range = NSRange(text.startIndex..., in: text)
        return regex.matches(in: text, range: range).compactMap { match in
            guard let number = Range(match.range(at: 1), in: text), let value = Double(text[number]), value.isFinite else { return nil }
            let isMilligrams = milligrams && match.numberOfRanges > 2 && match.range(at: 2).location != NSNotFound
            return isMilligrams ? value / 1_000 : value
        }
    }

    private static func pick(_ values: [Double], _ column: Int) -> Double? {
        values.indices.contains(column) ? values[column] : values.first
    }

    private static func round(_ value: Double, _ nutrient: Nutrient) -> Double {
        nutrient == .energy ? value.rounded() : (value * 10).rounded() / 10
    }

    private static func has(_ text: String, _ pattern: String) -> Bool {
        text.range(of: pattern, options: .regularExpression) != nil
    }

    private static func replace(_ text: String, _ pattern: String, _ template: String) -> String {
        text.replacingOccurrences(of: pattern, with: template, options: .regularExpression)
    }
}
