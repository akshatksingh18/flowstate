import Foundation

/// The owned logs as six CSV files for a spreadsheet: food, water, weights, tape, sets and tags, oldest first.
/// Every value has a unit column, in the unit it was typed in (tape in the unit Body shows). Not
/// encrypted, can't be restored from, and photos are left out. Pure.
struct Spreadsheet: Equatable {
    struct File: Equatable {
        let name: String
        let header: [String]
        let rows: [[String]]

        /// UTF-8 with a byte-order mark, so Excel reads accented names right; CRLF line ends.
        var data: Data {
            let text = ([header] + rows).map { $0.map(Spreadsheet.field).joined(separator: ",") }.joined(separator: "\r\n") + "\r\n"
            return Data([0xEF, 0xBB, 0xBF]) + Data(text.utf8)
        }
    }

    let files: [File]

    static func make(food: [FoodEntry], weights: [WeightReading], measurements: [BodyMeasurement], workouts: [LiftWorkout],
                     tags: [NightTags] = [], water: [WaterDrink] = [], length: Preferences.LengthUnit, calendar: Calendar = .current) -> Spreadsheet {
        func time(_ date: Date) -> String {
            let parts = calendar.dateComponents([.hour, .minute], from: date)
            return String(format: "%02d:%02d", parts.hour ?? 0, parts.minute ?? 0)
        }

        let foodRows = food.sorted { $0.eatenAt < $1.eatenAt }.map { entry -> [String] in
            let n = entry.nutrients
            return [entry.day.key, time(entry.eatenAt), entry.slot.rawValue, entry.name, number(entry.amount), unitName(entry.unit),
                    number(n.energy), number(n.protein), number(n.carbs), number(n.fat), number(n.fiber), number(n.caffeine)]
        }

        let waterRows = water.sorted { $0.drankAt < $1.drankAt }.map { drink -> [String] in
            [Day(drink.drankAt, calendar: calendar).key, time(drink.drankAt), number(drink.millilitres), "ml"]
        }

        let weightRows = weights.sorted { $0.measuredAt < $1.measuredAt }.map { reading -> [String] in
            [reading.day.key, time(reading.measuredAt), number(reading.enteredUnit.value(fromKilograms: reading.kilograms)),
             reading.enteredUnit.rawValue]
        }

        let siteOrder = Dictionary(uniqueKeysWithValues: BodySite.allCases.enumerated().map { ($0.element.rawValue, $0.offset) })
        let tapeRows = measurements.sorted { $0.recordedAt < $1.recordedAt }.flatMap { measurement -> [[String]] in
            measurement.inches.sorted { a, b in
                (siteOrder[a.key] ?? Int.max, a.key) < (siteOrder[b.key] ?? Int.max, b.key)
            }.map { raw, inches in
                [measurement.day.key, BodySite(rawValue: raw)?.name ?? raw, number(length.value(fromInches: inches)), length.rawValue]
            }
        }

        let setRows = workouts.sorted { $0.startedAt < $1.startedAt }.flatMap { workout -> [[String]] in
            let day = Day(workout.startedAt, calendar: calendar).key
            let session = workout.splitName ?? "Workout"
            return workout.exercises.flatMap { exercise in
                exercise.sets.sorted { $0.completedAt < $1.completedAt }.enumerated().map { index, lift in
                    [day, session, exercise.name, "\(index + 1)", number(lift.load), exercise.unit.rawValue, exercise.loadMode == .timed ? "" : "\(lift.reps)",
                     lift.isWarmUp ? "yes" : "no", lift.isDrop ? "yes" : "no",
                     exercise.loadMode == .timed ? "\(lift.reps)" : "", lift.sides.map { "\($0.left)" } ?? "", lift.sides.map { "\($0.right)" } ?? ""]
                }
            }
        }

        // A night's tags under the morning it ended: each tapped one, then each automatic one dropped.
        let tagRows = tags.sorted { $0.day < $1.day }.flatMap { night -> [[String]] in
            night.tapped.map { [night.day.key, $0, "tapped", $0 == TagName.alcohol ? number(night.drinks.map(Double.init)) : ""] }
                + night.dropped.map { [night.day.key, $0, "dropped", ""] }
        }

        return Spreadsheet(files: [
            File(name: "food.csv", header: ["date", "time", "meal", "food", "amount", "unit", "kcal", "protein_g", "carbs_g", "fat_g", "fibre_g", "caffeine_mg"],
                 rows: foodRows),
            File(name: "water.csv", header: ["date", "time", "amount", "unit"], rows: waterRows),
            File(name: "weights.csv", header: ["date", "time", "weight", "unit"], rows: weightRows),
            File(name: "measurements.csv", header: ["date", "site", "value", "unit"], rows: tapeRows),
            File(name: "sets.csv", header: ["date", "session", "exercise", "set", "weight", "unit", "reps", "warm_up", "drop", "seconds", "left", "right"], rows: setRows),
            File(name: "tags.csv", header: ["date", "tag", "kind", "drinks"], rows: tagRows),
        ])
    }

    /// The zip's name without ".zip": "FlowState 2026-12-02".
    static func name(on day: Day) -> String { "FlowState \(day.key)" }

    /// Up to two decimals with no trailing zeros, in a dot-decimal form any spreadsheet reads; empty when unknown.
    static func number(_ value: Double?) -> String {
        guard let value, value.isFinite else { return "" }
        var text = String(format: "%.2f", locale: Locale(identifier: "en_US_POSIX"), (value * 100).rounded() / 100)
        while text.contains("."), text.hasSuffix("0") { text.removeLast() }
        if text.hasSuffix(".") { text.removeLast() }
        return text == "-0" ? "0" : text
    }

    /// One CSV field: quoted when it holds a comma, quote or line break. Text a spreadsheet would run
    /// as a formula starts with an apostrophe instead.
    static func field(_ text: String) -> String {
        var text = text
        if let first = text.unicodeScalars.first, "=+-@\t\r".unicodeScalars.contains(first), Double(text) == nil { text = "'" + text }
        guard text.unicodeScalars.contains(where: { ",\"\n\r".unicodeScalars.contains($0) }) else { return text }
        return "\"" + text.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }

    private static func unitName(_ unit: FoodUnit) -> String {
        switch unit {
        case .gram: "g"
        case .milliliter: "ml"
        case .piece: "piece"
        case .portion: "portion"
        }
    }
}
