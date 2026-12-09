import Foundation

/// A food from USDA FoodData Central's Foundation Foods: measured nutrients per 100 g.
struct USDAFood: Equatable, Identifiable {
    /// FoodData Central's ID.
    let id: Int
    let name: String
    let category: String
    /// Per 100 g; a nutrient USDA doesn't list stays nil.
    let nutrients: Nutrients

    /// A new food for My foods, in grams.
    var food: Food {
        Food(name: name, category: category, unit: .gram, nutrientsPerBase: nutrients, source: .usda)
    }
}

/// USDA's Foundation Foods, bundled with the app and searched on the phone: no request leaves it.
/// Trimmed from the April 2026 release to names and energy, protein, carbs, fat and fibre per 100 g;
/// foods USDA lists without energy are left out rather than estimated. The data is public domain
/// (CC0 1.0, fdc.nal.usda.gov).
enum USDAFoods {
    static let attribution = "Foods marked USDA come from USDA FoodData Central (public domain), stored on this iPhone."
    static let resource = "USDAFoods"
    static let limit = 20

    private struct File: Decodable {
        let foods: [[Field]]
    }

    private enum Field: Decodable {
        case number(Double), text(String), none

        init(from decoder: Decoder) throws {
            let value = try decoder.singleValueContainer()
            if value.decodeNil() {
                self = .none
            } else if let number = try? value.decode(Double.self) {
                self = .number(number)
            } else {
                self = .text(try value.decode(String.self))
            }
        }

        var number: Double? { if case .number(let value) = self { value } else { nil } }
        var text: String? { if case .text(let value) = self { value } else { nil } }
    }

    /// Reads the bundled file's rows: `[fdcId, name, category, kcal, protein, carbs, fat, fiber]`.
    static func decode(_ data: Data) throws -> [USDAFood] {
        try JSONDecoder().decode(File.self, from: data).foods.compactMap { row in
            guard row.count >= 8, let id = row[0].number, let name = row[1].text, !name.isEmpty,
                  let energy = row[3].number, energy.isFinite, energy >= 0 else { return nil }
            let nutrients = Nutrients(energy: energy, protein: row[4].number, carbs: row[5].number, fat: row[6].number,
                                      fiber: row[7].number)
            return USDAFood(id: Int(id), name: name, category: row[2].text ?? "", nutrients: nutrients)
        }
    }

    enum Failure: Error, Equatable {
        case missing
    }

    /// The bundled foods, or why they couldn't be read.
    static let loaded = load(from: Bundle(for: BundleMarker.self))

    /// The bundled foods; empty when the file is missing or unreadable, which `problem` says.
    static var all: [USDAFood] {
        if case .success(let foods) = loaded { foods } else { [] }
    }

    /// Words for the search list when the bundled foods couldn't be read; nil when they were.
    static var problem: String? { problem(loaded) }

    static func load(from bundle: Bundle) -> Result<[USDAFood], Error> {
        Result {
            guard let url = bundle.url(forResource: resource, withExtension: "json") else { throw Failure.missing }
            return try decode(Data(contentsOf: url))
        }
    }

    static func problem(_ loaded: Result<[USDAFood], Error>) -> String? {
        switch loaded {
        case .success: nil
        case .failure(Failure.missing): "The offline USDA foods are missing from this install, so only your own foods are searched."
        case .failure(let error): "The offline USDA foods couldn't be read (\(error.localizedDescription)), so only your own foods are searched."
        }
    }

    /// Foods whose name has every typed word, shortest name first, leaving out names already in My foods.
    static func search(_ query: String, in foods: [USDAFood] = all, excluding names: Set<String> = []) -> [USDAFood] {
        guard !query.trimmingCharacters(in: .whitespaces).isEmpty else { return [] }
        let mine = Set(names.map { $0.lowercased() })
        return foods.filter { !mine.contains($0.name.lowercased()) && FoodPicker.matches(query, $0.name, $0.category) }
            .sorted { a, b in
                let first = starts(a.name, query), second = starts(b.name, query)
                if first != second { return first }
                return a.name.count == b.name.count ? a.name < b.name : a.name.count < b.name.count
            }
            .prefix(limit)
            .map { $0 }
    }

    private static func starts(_ name: String, _ query: String) -> Bool {
        guard let word = query.split(whereSeparator: \.isWhitespace).first else { return false }
        return name.range(of: word, options: [.caseInsensitive, .diacriticInsensitive, .anchored]) != nil
    }
}

private final class BundleMarker {}
