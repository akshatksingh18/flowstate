import Foundation

/// The barcode lookup: the app's only network request. It sends nothing but the barcode, only
/// after the user turns it on, and its result is a draft the user checks before saving, never
/// a measurement. Implausible values are dropped rather than guessed.
enum OpenFoodFacts {
    static let attribution = "Contains information from Open Food Facts, available under the Open Database License."

    enum Failure: Error, Equatable {
        case notAllowed
        case invalidBarcode
        case notFound
        case badResponse(Int)
        case unreadable
    }

    /// A product as Open Food Facts describes it, after the plausibility gates.
    struct Product: Equatable {
        let barcode: String
        let name: String
        let brand: String
        let per100: Nutrients
        /// One serving in grams, when the record states it plausibly (1 to 2000 g).
        let servingGrams: Double?
        let servingLabel: String
        /// The record carries Open Food Facts' own data-quality errors, or a gate dropped values.
        let needsCheck: Bool

        func draftFood(now: Date = .now) -> Food {
            Food(name: name, brand: brand, barcode: barcode, unit: .gram, nutrientsPerBase: per100,
                 servingAmount: servingGrams, servingLabel: servingLabel, source: .barcode, createdAt: now)
        }
    }

    // MARK: Consent

    private static let consentKey = "openFoodFactsLookupAllowed"

    /// Off until the user turns it on.
    static func isAllowed(_ defaults: UserDefaults = .standard) -> Bool { defaults.bool(forKey: consentKey) }

    static func setAllowed(_ allowed: Bool, _ defaults: UserDefaults = .standard) { defaults.set(allowed, forKey: consentKey) }

    /// Whether the user has answered the first-scan question either way.
    static func hasAnswered(_ defaults: UserDefaults = .standard) -> Bool { defaults.object(forKey: consentKey) != nil }

    // MARK: Lookup

    private static let session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 12
        configuration.httpCookieStorage = nil
        configuration.urlCache = nil
        return URLSession(configuration: configuration)
    }()

    static func lookup(_ barcode: String, defaults: UserDefaults = .standard) async throws -> Product {
        guard isAllowed(defaults) else { throw Failure.notAllowed }
        guard let request = request(for: barcode) else { throw Failure.invalidBarcode }
        let (data, response) = try await session.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        if status == 404 { throw Failure.notFound }
        guard status == 200 else { throw Failure.badResponse(status) }
        return try parse(data, barcode: barcode)
    }

    /// Nil for anything that is not a plausible retail barcode.
    static func request(for barcode: String) -> URLRequest? {
        guard isValidBarcode(barcode),
              var components = URLComponents(string: "https://world.openfoodfacts.org/api/v2/product/\(barcode)")
        else { return nil }
        components.queryItems = [URLQueryItem(name: "fields", value: "product_name,product_name_en,brands,serving_quantity,serving_size,data_quality_errors_tags,nutriments")]
        guard let url = components.url else { return nil }
        var request = URLRequest(url: url)
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
        request.setValue("FlowState/\(version) (personal iOS app)", forHTTPHeaderField: "User-Agent")
        return request
    }

    /// EAN-8, UPC-A, EAN-13 or GTIN-14 digits with a valid GS1 check digit.
    static func isValidBarcode(_ barcode: String) -> Bool {
        let digits = barcode.compactMap(\.wholeNumberValue)
        guard [8, 12, 13, 14].contains(barcode.count), digits.count == barcode.count, barcode.allSatisfy(\.isASCII),
              let check = digits.last
        else { return false }
        let weighted = digits.dropLast().reversed().enumerated().reduce(0) { sum, item in
            sum + item.element * (item.offset.isMultiple(of: 2) ? 3 : 1)
        }
        return (10 - weighted % 10) % 10 == check
    }

    // MARK: Parse and gates

    static func parse(_ data: Data, barcode: String) throws -> Product {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { throw Failure.unreadable }
        guard (root["status"] as? Int) != 0, let product = root["product"] as? [String: Any] else { throw Failure.notFound }
        let nutriments = product["nutriments"] as? [String: Any] ?? [:]
        let servingGrams = number(product["serving_quantity"]).flatMap { (1...2000).contains($0) ? $0 : nil }

        var per100 = Nutrients()
        let keys: [(Nutrient, String)] = [(.protein, "proteins"), (.carbs, "carbohydrates"), (.fat, "fat"), (.fiber, "fiber")]
        for (nutrient, key) in keys {
            per100[nutrient] = value(nutriments, key, servingGrams: servingGrams)
        }
        per100.energy = value(nutriments, "energy-kcal", servingGrams: servingGrams)
            ?? value(nutriments, "energy", servingGrams: servingGrams).map { $0 / 4.184 }
        // Open Food Facts stores caffeine in grams.
        per100.caffeine = value(nutriments, "caffeine", servingGrams: servingGrams).map { $0 * 1_000 }

        let gated = gate(per100)
        let name = text(product["product_name_en"]) ?? text(product["product_name"]) ?? "Unnamed product"
        let flagged = !((product["data_quality_errors_tags"] as? [Any])?.isEmpty ?? true)
        return Product(
            barcode: barcode,
            name: name,
            brand: text(product["brands"])?.split(separator: ",").first?.trimmingCharacters(in: .whitespaces) ?? "",
            per100: gated,
            servingGrams: servingGrams,
            servingLabel: text(product["serving_size"]) ?? "",
            needsCheck: flagged || gated != per100
        )
    }

    /// mg per 100 g; ground coffee is about 1,000–2,000.
    static let maximumCaffeine = 5_000.0

    /// Drops values no real food has, per 100 g: energy above 900 kcal, caffeine above
    /// `maximumCaffeine` mg; every macro when one is
    /// negative or above 100 g, or protein, carbs and fat sum above 105 g; and energy more than
    /// 25 % (at least 50 kcal) away from 4 kcal/g protein and carbs plus 9 kcal/g fat.
    static func gate(_ raw: Nutrients) -> Nutrients {
        var result = raw
        if let energy = result.energy, !(0...900).contains(energy) { result.energy = nil }
        if let caffeine = result.caffeine, !(0...maximumCaffeine).contains(caffeine) { result.caffeine = nil }
        let macros: [Nutrient] = [.protein, .carbs, .fat, .fiber]
        let known = macros.compactMap { result[$0] }
        let sum = [Nutrient.protein, .carbs, .fat].compactMap { result[$0] }.reduce(0, +)
        if known.contains(where: { !(0...100).contains($0) }) || sum > 105 {
            for macro in macros { result[macro] = nil }
        }
        if let energy = result.energy, let protein = result.protein, let carbs = result.carbs, let fat = result.fat {
            let estimate = 4 * protein + 4 * carbs + 9 * fat
            if abs(energy - estimate) > max(0.25 * estimate, 50) { result.energy = nil }
        }
        return result
    }

    /// A per-100 g value, or the per-serving value rebased when the serving mass is known.
    private static func value(_ nutriments: [String: Any], _ key: String, servingGrams: Double?) -> Double? {
        if let per100 = number(nutriments["\(key)_100g"]) { return per100 }
        guard let servingGrams, let perServing = number(nutriments["\(key)_serving"]) else { return nil }
        return perServing * 100 / servingGrams
    }

    /// Open Food Facts sends numbers as numbers or as strings.
    private static func number(_ value: Any?) -> Double? {
        let parsed: Double? = switch value {
        case let number as NSNumber: number.doubleValue
        case let string as String: Double(string.trimmingCharacters(in: .whitespaces))
        default: nil
        }
        return parsed.flatMap { $0.isFinite ? $0 : nil }
    }

    private static func text(_ value: Any?) -> String? {
        guard let string = (value as? String)?.trimmingCharacters(in: .whitespacesAndNewlines), !string.isEmpty else { return nil }
        return string
    }
}
