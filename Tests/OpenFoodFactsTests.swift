import XCTest
@testable import FlowState

final class OpenFoodFactsTests: XCTestCase {
    func testBarcodeNeedsRetailLengthDigitsAndCheckDigit() {
        XCTAssertTrue(OpenFoodFacts.isValidBarcode("4006381333931"))
        XCTAssertTrue(OpenFoodFacts.isValidBarcode("96385074"))
        XCTAssertTrue(OpenFoodFacts.isValidBarcode("036000291452"))
        XCTAssertFalse(OpenFoodFacts.isValidBarcode("4006381333932"))
        XCTAssertFalse(OpenFoodFacts.isValidBarcode("40063813339"))
        XCTAssertFalse(OpenFoodFacts.isValidBarcode("40063813a3931"))
        XCTAssertNil(OpenFoodFacts.request(for: "../me"))
    }

    func testRequestSendsOnlyTheBarcodeAndFields() throws {
        let request = try XCTUnwrap(OpenFoodFacts.request(for: "4006381333931"))
        let url = try XCTUnwrap(request.url)
        XCTAssertEqual(url.host, "world.openfoodfacts.org")
        XCTAssertEqual(url.path, "/api/v2/product/4006381333931")
        XCTAssertEqual(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.map(\.name), ["fields"])
        XCTAssertTrue(request.value(forHTTPHeaderField: "User-Agent")?.hasPrefix("FlowState/") ?? false)
    }

    func testConsentIsOffUntilTurnedOn() async throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "OpenFoodFactsTests"))
        defaults.removePersistentDomain(forName: "OpenFoodFactsTests")
        XCTAssertFalse(OpenFoodFacts.isAllowed(defaults))
        do {
            _ = try await OpenFoodFacts.lookup("4006381333931", defaults: defaults)
            XCTFail("Lookup ran without consent")
        } catch {
            XCTAssertEqual(error as? OpenFoodFacts.Failure, .notAllowed)
        }
        OpenFoodFacts.setAllowed(true, defaults)
        XCTAssertTrue(OpenFoodFacts.isAllowed(defaults))
    }

    func testGatesDropImplausibleValues() {
        let plausible = Nutrients(energy: 389, protein: 16.9, carbs: 66.3, fat: 6.9, fiber: 10.6)
        XCTAssertEqual(OpenFoodFacts.gate(plausible), plausible)
        XCTAssertNil(OpenFoodFacts.gate(Nutrients(energy: 950, protein: 0, carbs: 0, fat: 100)).energy)

        let macroOver100 = OpenFoodFacts.gate(Nutrients(energy: 400, protein: 120, carbs: 1, fat: 1))
        XCTAssertNil(macroOver100.protein)
        XCTAssertNil(macroOver100.carbs)
        XCTAssertEqual(macroOver100.energy, 400)

        XCTAssertNil(OpenFoodFacts.gate(Nutrients(protein: 40, carbs: 40, fat: 30)).fat)
        // 4·10 + 4·10 + 9·10 = 170 kcal; 300 is far outside 25 %.
        XCTAssertNil(OpenFoodFacts.gate(Nutrients(energy: 300, protein: 10, carbs: 10, fat: 10)).energy)
        // Small foods get the 50 kcal floor: 20 kcal against an estimate of 0.
        XCTAssertEqual(OpenFoodFacts.gate(Nutrients(energy: 20, protein: 0, carbs: 0, fat: 0)).energy, 20)
    }

    func testParseRebasesServingsAndConvertsKilojoules() throws {
        let json = """
        {"status":1,"product":{"product_name":"Granola","brands":"Acme, Acme Foods","serving_quantity":"40",
         "serving_size":"40 g","data_quality_errors_tags":[],
         "nutriments":{"energy_100g":1883,"proteins_serving":4,"carbohydrates_100g":"62","fat_100g":18}}}
        """
        let product = try OpenFoodFacts.parse(Data(json.utf8), barcode: "4006381333931")
        XCTAssertEqual(product.name, "Granola")
        XCTAssertEqual(product.brand, "Acme")
        XCTAssertEqual(product.servingGrams, 40)
        XCTAssertEqual(product.per100.energy ?? 0, 450, accuracy: 0.1)
        XCTAssertEqual(product.per100.protein ?? 0, 10, accuracy: 0.001)
        XCTAssertEqual(product.per100.carbs, 62)
        XCTAssertNil(product.per100.fiber)
        XCTAssertFalse(product.needsCheck)

        let food = product.draftFood()
        XCTAssertEqual(food.source, .barcode)
        XCTAssertEqual(food.barcode, "4006381333931")
        XCTAssertEqual(food.servingAmount, 40)
    }

    func testParseFlagsQualityErrorsAndMissingProducts() throws {
        let flagged = """
        {"status":1,"product":{"product_name":"Bar","data_quality_errors_tags":["en:energy-value-in-kcal-does-not-match"],
         "nutriments":{"energy-kcal_100g":2000}}}
        """
        let product = try OpenFoodFacts.parse(Data(flagged.utf8), barcode: "96385074")
        XCTAssertTrue(product.needsCheck)
        XCTAssertNil(product.per100.energy)

        XCTAssertThrowsError(try OpenFoodFacts.parse(Data(#"{"status":0}"#.utf8), barcode: "96385074")) {
            XCTAssertEqual($0 as? OpenFoodFacts.Failure, .notFound)
        }
        XCTAssertThrowsError(try OpenFoodFacts.parse(Data("not json".utf8), barcode: "96385074")) {
            XCTAssertEqual($0 as? OpenFoodFacts.Failure, .unreadable)
        }
    }

    func testCaffeineComesInGramsAndIsKeptInMilligrams() throws {
        let json = """
        {"status":1,"product":{"product_name":"Cold brew","data_quality_errors_tags":[],
         "nutriments":{"energy-kcal_100g":2,"proteins_100g":0.1,"carbohydrates_100g":0,"fat_100g":0,"caffeine_100g":0.06}}}
        """
        let product = try OpenFoodFacts.parse(Data(json.utf8), barcode: "4006381333932")
        XCTAssertEqual(product.per100.caffeine ?? 0, 60, accuracy: 1e-9)
        XCTAssertNil(OpenFoodFacts.gate(Nutrients(energy: 2, caffeine: 9_000)).caffeine, "more than any real food")
    }
}
