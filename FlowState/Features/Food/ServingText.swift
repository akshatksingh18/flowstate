import Foundation

/// A food's serving as the add lists show it: "1 scoop · 30 g", "30 g", "Per 100 g".
enum ServingText {
    static func line(_ food: Food, amount: Double) -> String {
        let base = FoodModel.amount(amount, food.unit)
        if food.servingAmount != nil {
            let label = tidy(food.servingLabel)
            if label.isEmpty { return "Serving · \(base)" }
            // A label that already ends in the weight says it once.
            return label == base || label.hasSuffix("(\(base))") ? label : "\(label) · \(base)"
        }
        if let own = food.ownUnits.first { return "\(own.count(1)) · \(base)" }
        return "Per \(base)"
    }

    /// Labels from barcodes and imports: "30g" reads "30 g", "150.0 g" "150 g" and "1 pieces" "1 piece".
    static func tidy(_ label: String) -> String {
        label.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: #"(\d)\.0+(?!\d)"#, with: "$1", options: .regularExpression)
            .replacingOccurrences(of: #"(\d)(g|ml)\b"#, with: "$1 $2", options: .regularExpression)
            .replacingOccurrences(of: #"^1 (piece|slice|link|scoop|serving|portion|cup|egg)s\b"#, with: "1 $1", options: .regularExpression)
    }
}
