import XCTest
@testable import FlowState

/// Reading a nutrition label's text: European and US tables, columns, servings and the camera's rows.
final class LabelReaderTests: XCTestCase {
    func testAEuropeanTableReadsItsPer100Column() throws {
        let reading = try XCTUnwrap(LabelReader.read([
            "Nutrition",
            "Typical values Per 100g Per serving (40g)",
            "Energy 1550kJ / 370kcal 620kJ / 148kcal",
            "Fat 7,0 g 2.8 g",
            "of which saturates 1.2 g 0.5 g",
            "Carbohydrate 60 g 24 g",
            "of which sugars 1 g 0.4 g",
            "Fibre 9.4 g 3.8 g",
            "Protein 13 g 5.2 g",
            "Salt 0.02 g 0.01 g",
        ]))
        XCTAssertEqual(reading.basis, .per100)
        XCTAssertEqual(reading.unit, .gram)
        XCTAssertEqual(reading.servingAmount, 40)
        XCTAssertEqual(reading.nutrients, Nutrients(energy: 370, protein: 13, carbs: 60, fat: 7, fiber: 9.4))
        XCTAssertTrue(reading.note.contains("per 100 g"))
    }

    func testThePer100ColumnIsFoundWhenServingComesFirst() throws {
        let reading = try XCTUnwrap(LabelReader.read(["Per serving (30 g) Per 100 g", "Energy 450 kJ 1500 kJ", "Protein 3 g 10 g"]))
        XCTAssertEqual(reading.nutrients.energy, 359)
        XCTAssertEqual(reading.nutrients.protein, 10)
        XCTAssertNil(reading.nutrients.fat)
    }

    func testAUSLabelIsTurnedIntoPer100WithItsServingWeight() throws {
        let reading = try XCTUnwrap(LabelReader.read([
            "Nutrition Facts", "8 servings per container", "Serving size 2/3 cup (55g)", "Amount per serving",
            "Calories 230", "% Daily Value*", "Total Fat 8g 10%", "Saturated Fat 1g 5%", "Trans Fat Og",
            "Sodium 160mg 7%", "Total Carbohydrate 37g 13%", "Dietary Fiber 4g 14%", "Total Sugars 12g", "Protein 3g",
        ]))
        XCTAssertEqual(reading.basis, .fromServing)
        XCTAssertEqual(reading.unit, .gram)
        XCTAssertEqual(reading.servingAmount, 55)
        XCTAssertEqual(reading.nutrients, Nutrients(energy: 418, protein: 5.5, carbs: 67.3, fat: 14.5, fiber: 7.3))
        XCTAssertTrue(reading.note.contains("55 g"))
    }

    func testAServingWithoutAWeightIsSavedPerServing() throws {
        let reading = try XCTUnwrap(LabelReader.read(["Per bar", "Calories 200", "Protein 20g"]))
        XCTAssertEqual(reading.basis, .perServing)
        XCTAssertEqual(reading.unit, .piece)
        XCTAssertEqual(reading.nutrients, Nutrients(energy: 200, protein: 20))
    }

    func testMilligramsAndMissingNumbers() throws {
        let reading = try XCTUnwrap(LabelReader.read(["Per 100 ml", "Energy 42 kcal", "Fibre 900 mg"]))
        XCTAssertEqual(reading.unit, .milliliter)
        XCTAssertEqual(reading.nutrients.fiber, 0.9)
        XCTAssertNil(reading.nutrients.protein)
        XCTAssertNil(LabelReader.read(["Ingredients: oats, salt"]))
        XCTAssertNil(LabelReader.read([]))
    }

    func testThePiecesJoinIntoRows() {
        let pieces = [
            LabelReader.Piece(text: "Protein", x: 0.1, y: 0.50, height: 0.04),
            LabelReader.Piece(text: "13 g", x: 0.7, y: 0.51, height: 0.04),
            LabelReader.Piece(text: "370 kcal", x: 0.6, y: 0.305, height: 0.04),
            LabelReader.Piece(text: "Energy", x: 0.1, y: 0.30, height: 0.04),
        ]
        XCTAssertEqual(LabelReader.rows(pieces), ["Energy 370 kcal", "Protein 13 g"])
        XCTAssertEqual(LabelReader.read(LabelReader.rows(pieces))?.nutrients, Nutrients(energy: 370, protein: 13))
    }
}
