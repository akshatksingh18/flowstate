import SQLite3
import XCTest
@testable import FlowState

final class WhoopFoodsTests: XCTestCase {
    private let now = TestCalendar.date(2026, 12, 16, 9, 0)

    func testPlanKeepsTheFiveNutrientsAndSkipsWhatIsThere() {
        let rows = [
            WhoopFoodFile.Row(key: "a", name: "  Greek  yogurt 0% ", brand: "Fage", category: "Dairy", servingAmount: 170,
                              servingLabel: "1 pot", energy: 59, protein: 10.3, carbs: 3.6, fat: 0.2, fiber: 0,
                              createdAt: TestCalendar.date(2026, 3, 1, 8, 0)),
            WhoopFoodFile.Row(key: "b", name: "Semi-skimmed milk", unit: "ml", energy: 50, protein: 3.6, carbs: 4.8, fat: 1.8),
            WhoopFoodFile.Row(key: "5000159484695", name: "Oat bar", brand: "Nature Valley", energy: 470, source: "barcode"),
            WhoopFoodFile.Row(key: "c", name: "oats", brand: "QUAKER", energy: 379),
            WhoopFoodFile.Row(key: "d", name: "Milk ", unit: "ml", energy: 50),
            WhoopFoodFile.Row(key: "e", name: "Milk", unit: "ml", energy: 64),
            WhoopFoodFile.Row(key: "f", name: "", energy: 100),
            WhoopFoodFile.Row(key: "g", name: "Black coffee", servingAmount: 0, energy: nil, protein: -1),
        ]
        let existing = [Food(name: "Oats", brand: "Quaker", nutrientsPerBase: Nutrients(energy: 379))]
        let plan = WhoopFoods.plan(rows, existing: existing, now: now)

        XCTAssertEqual(plan.add.map(\.name), ["Greek yogurt 0%", "Milk", "Oat bar", "Semi-skimmed milk"], "A–Z, spaces tidied")
        XCTAssertEqual(plan.alreadyThere, 2, "Oats by name and brand in any case, and the second Milk")
        XCTAssertEqual(plan.unusable, 2, "no name; no nutrient, a negative one counts as none")

        let yogurt = plan.add[0]
        XCTAssertEqual(yogurt.brand, "Fage")
        XCTAssertEqual(yogurt.category, "Dairy")
        XCTAssertEqual(yogurt.unit, .gram)
        XCTAssertEqual(yogurt.nutrientsPerBase, Nutrients(energy: 59, protein: 10.3, carbs: 3.6, fat: 0.2, fiber: 0))
        XCTAssertEqual(yogurt.servingAmount, 170)
        XCTAssertEqual(yogurt.servingLabel, "1 pot")
        XCTAssertEqual(yogurt.source, .label)
        XCTAssertNil(yogurt.barcode)
        XCTAssertEqual(yogurt.createdAt, TestCalendar.date(2026, 3, 1, 8, 0))

        XCTAssertEqual(plan.add[1].createdAt, now, "no date in the file: added now")
        XCTAssertEqual(plan.add[3].unit, .milliliter)
        XCTAssertEqual(plan.add[2].barcode, "5000159484695", "a scanned product keeps its barcode, so a scan finds it")
        XCTAssertEqual(plan.add[2].source, .barcode)
        XCTAssertNil(WhoopFoods.food(WhoopFoodFile.Row(key: "x", name: "Water", servingAmount: 0)))
    }

    func testAFoodInItsOwnUnitComesAcrossByWeightWithThatUnit() throws {
        // WHOOP stores 110 kcal a link as 11,000 per 100 links; with no weight it is a piece.
        let sausage = WhoopFoodFile.Row(key: "s", name: "Andouille chicken sausage", unit: "link", servingAmount: 1,
                                        energy: 11_000, protein: 1_300, carbs: 100, fat: 600, fiber: 0)
        let food = try XCTUnwrap(WhoopFoods.food(sausage, now: now))
        XCTAssertEqual(food.unit, .piece)
        XCTAssertEqual(food.nutrientsPerBase.energy ?? 0, 110, accuracy: 0.001)
        XCTAssertEqual(food.nutrientsPerBase.protein ?? 0, 13, accuracy: 0.001)
        XCTAssertEqual(food.nutrientsPerBase.fat ?? 0, 6, accuracy: 0.001)
        XCTAssertEqual(food.servingAmount, 1)
        XCTAssertEqual(food.servingLabel, "1 link")
        XCTAssertEqual(WhoopFoods.line(food), "P 13 C 1 F 6 Fi 0 per link")

        // "1 link = 71 g" is stored as a gram measure of 1/71 link: by the gram, with the link its own.
        var weighed = sausage
        weighed.measures = #"[{"l":"g","a":0.014084507042253521}]"#
        let link = try XCTUnwrap(WhoopFoods.food(weighed, now: now))
        XCTAssertEqual(link.unit, .gram)
        XCTAssertEqual(link.nutrientsPerBase.energy ?? 0, 110 / 0.71, accuracy: 0.01)
        XCTAssertEqual(link.ownUnits.count, 1)
        XCTAssertEqual(link.ownUnits[0].name, "link")
        XCTAssertEqual(link.ownUnits[0].amount, 71, accuracy: 0.001)
        XCTAssertEqual(link.nutrients(amount: 142).energy ?? 0, 220, accuracy: 0.01)
        XCTAssertEqual(link.servingAmount ?? 0, 71, accuracy: 0.001)
        XCTAssertEqual(link.servingLabel, "1 link")
        XCTAssertEqual(WhoopFoods.line(link), "P 13 C 1 F 6 Fi 0 per link (71 g)")
        XCTAssertEqual(WhoopFoods.listed(link).nutrients.energy ?? 0, 110, accuracy: 0.01)

        let labelled = WhoopFoodFile.Row(key: "w", name: "Whey", unit: "scoop", servingAmount: 1, servingLabel: "1 scoop (31 g)",
                                         energy: 12_000)
        XCTAssertEqual(try XCTUnwrap(WhoopFoods.food(labelled, now: now)).servingLabel, "1 scoop (31 g)")
        XCTAssertEqual(WhoopFoods.unit("Grams"), .gram)
        XCTAssertEqual(WhoopFoods.unit(" ML "), .milliliter)
        XCTAssertEqual(WhoopFoods.unit(""), .gram)
    }

    func testAWeighedFoodKeepsItsNamedMeasuresAsItsOwnUnits() throws {
        // Whey by the gram, "1 scoop = 29 g": the serving is a scoop, the nutrients stay per 100 g.
        let whey = WhoopFoodFile.Row(key: "w", name: "Whey", unit: "g", servingAmount: 100,
                                     measures: #"[{"l":"g","a":1},{"l":"scoop","a":29}]"#, energy: 400, protein: 80)
        let food = try XCTUnwrap(WhoopFoods.food(whey, now: now))
        XCTAssertEqual(food.unit, .gram)
        XCTAssertEqual(food.nutrientsPerBase.energy, 400)
        XCTAssertEqual(food.servingAmount, 29)
        XCTAssertEqual(food.servingLabel, "1 scoop")
        XCTAssertEqual(food.ownUnits, [FoodMeasure(name: "scoop", amount: 29)], "the gram measure is the unit itself, not one of its own")
        XCTAssertEqual(food.nutrients(amount: 29).energy ?? 0, 116, accuracy: 0.001)
        XCTAssertEqual(WhoopFoods.line(food), "P 23.2 per scoop (29 g)")

        // "6 pieces = 85 g" is a piece of 85/6 g, typed with a count of 6.
        let biscuits = WhoopFoodFile.Row(key: "b", name: "Biscuits", measures: #"[{"l":"piece","a":14.1666667,"n":6}]"#,
                                         energy: 480)
        let six = try XCTUnwrap(WhoopFoods.food(biscuits, now: now))
        XCTAssertEqual(six.servingAmount ?? 0, 85, accuracy: 0.001)
        XCTAssertEqual(six.servingLabel, "6 pieces")

        // A damaged value reads as none, as in WHOOP.
        XCTAssertEqual(WhoopFoods.measures("not json"), [])
        XCTAssertEqual(WhoopFoods.measures(#"[{"l":"","a":5},{"l":"cup","a":-1}]"#), [])
    }

    func testImportKeepsTheWholeCountedServing() throws {
        var row = WhoopFoodFile.Row(key: "example", name: "Example biscuits", unit: "biscuit",
                                    servingAmount: 6, energy: 5_000)
        let counted = try XCTUnwrap(WhoopFoods.food(row, now: now))
        XCTAssertEqual(counted.unit, .piece)
        XCTAssertEqual(counted.servingAmount, 6)
        XCTAssertEqual(counted.servingLabel, "6 biscuits")
        XCTAssertEqual(WhoopFoods.listed(counted).nutrients.energy ?? 0, 300, accuracy: 1e-9)
        row.measures = #"[{"l":"g","a":0.07058823529411765}]"#
        let weighed = try XCTUnwrap(WhoopFoods.food(row, now: now))
        XCTAssertEqual(weighed.unit, .gram)
        XCTAssertEqual(weighed.servingAmount ?? 0, 85, accuracy: 0.00001)
        XCTAssertEqual(WhoopFoods.listed(weighed).nutrients.energy ?? 0, 300, accuracy: 0.00001)
        XCTAssertEqual(weighed.nutrients(amount: 42.5).energy ?? 0, 150, accuracy: 0.00001)
    }

    func testVolumeUnitIsExcludedFromNamedServings() {
        let juice = WhoopFoodFile.Row(key: "j", name: "Juice", unit: "ml",
                                      measures: #"[{"l":"milliliters","a":1},{"l":"glass","a":200}]"#, energy: 40)
        let shape = WhoopFoods.shape(juice)
        XCTAssertEqual(shape.unit, .milliliter)
        XCTAssertEqual(shape.own, [FoodMeasure(name: "glass", amount: 200)])
        XCTAssertEqual(shape.serving, 200)
    }

    func testWords() {
        let food = Food(name: "Greek yogurt", brand: "Fage", category: "Dairy",
                        nutrientsPerBase: Nutrients(energy: 59, protein: 10.34, carbs: 3.6, fat: 0.2, fiber: 0))
        let milk = Food(name: "Milk", unit: .milliliter, nutrientsPerBase: Nutrients(energy: 50, protein: 3.6))
        let plan = WhoopFoods.Plan(add: [food, milk], alreadyThere: 9, unusable: 1)
        XCTAssertEqual(WhoopFoods.title(plan), "12 saved foods in this file")
        XCTAssertEqual(WhoopFoods.skipped(plan), "9 are already in My foods by name and brand, so skipped. "
                       + "1 without a name or any of the five nutrients is left out.")
        XCTAssertEqual(WhoopFoods.button(plan), "Add 2 foods")
        XCTAssertEqual(WhoopFoods.added(plan), "Added 2 foods to My foods. 9 were already there.")
        XCTAssertEqual(WhoopFoods.line(food), "Fage · Dairy · P 10.3 C 3.6 F 0.2 Fi 0 per 100 g")
        XCTAssertEqual(WhoopFoods.line(milk), "P 3.6 per 100 ml")

        let one = WhoopFoods.Plan(add: [milk], alreadyThere: 0, unusable: 0)
        XCTAssertNil(WhoopFoods.skipped(one))
        XCTAssertEqual(WhoopFoods.title(one), "1 saved food in this file")
        XCTAssertEqual(WhoopFoods.added(one), "Added 1 food to My foods.")
    }

    func testReadsAnExportOldOrNew() throws {
        let new = try database("""
            CREATE TABLE food_def (key TEXT PRIMARY KEY, label TEXT NOT NULL, brand TEXT NOT NULL DEFAULT '',
              serving_g REAL, serving_label TEXT NOT NULL DEFAULT '', kcal_100 REAL, protein_g_100 REAL,
              carbs_g_100 REAL, fat_g_100 REAL, fibre_g_100 REAL, sugar_g_100 REAL, sodium_mg_100 REAL,
              source TEXT NOT NULL DEFAULT 'manual', created_at INTEGER NOT NULL,
              category TEXT NOT NULL DEFAULT '', unit TEXT NOT NULL DEFAULT 'g', measures_json TEXT);
            INSERT INTO food_def VALUES ('k1', 'Greek yogurt', 'Fage', 170, '1 pot', 59, 10.3, 3.6, 0.2, NULL, 3.2, 36,
              'manual', 1772352000000, 'Dairy', 'g', '[{"l":"pot","a":170}]');
            INSERT INTO food_def VALUES ('k2', 'Milk', '', NULL, '', 50, 3.6, 4.8, 1.8, 0, 4.8, 44, 'verified', 1772352000000, '', 'ml',
              NULL);
            """)
        let rows = try WhoopFoodFile.rows(at: new).sorted { $0.key < $1.key }
        XCTAssertEqual(rows, [
            WhoopFoodFile.Row(key: "k1", name: "Greek yogurt", brand: "Fage", category: "Dairy", unit: "g", servingAmount: 170,
                              servingLabel: "1 pot", measures: #"[{"l":"pot","a":170}]"#, energy: 59, protein: 10.3, carbs: 3.6,
                              fat: 0.2, fiber: nil,
                              source: "manual", createdAt: Date(timeIntervalSince1970: 1_772_352_000)),
            WhoopFoodFile.Row(key: "k2", name: "Milk", unit: "ml", energy: 50, protein: 3.6, carbs: 4.8, fat: 1.8, fiber: 0,
                              source: "verified", createdAt: Date(timeIntervalSince1970: 1_772_352_000)),
        ])

        let old = try database("""
            CREATE TABLE food_def (key TEXT PRIMARY KEY, label TEXT NOT NULL, brand TEXT NOT NULL DEFAULT '',
              serving_g REAL, serving_label TEXT NOT NULL DEFAULT '', kcal_100 REAL, protein_g_100 REAL,
              carbs_g_100 REAL, fat_g_100 REAL, fibre_g_100 REAL, source TEXT NOT NULL DEFAULT 'manual',
              created_at INTEGER NOT NULL);
            INSERT INTO food_def VALUES ('k1', 'Rice', '', NULL, '', 130, 2.7, 28, 0.3, 0.4, 'manual', 1772352000000);
            """)
        let oldRows = try WhoopFoodFile.rows(at: old)
        XCTAssertEqual(oldRows.map(\.name), ["Rice"])
        XCTAssertEqual(oldRows.first?.unit, "g", "before WHOOP had units, every food was in grams")
        XCTAssertEqual(oldRows.first?.category, "")
    }

    func testRefusesAFileThatIsNotAnExport() throws {
        let other = try database("CREATE TABLE notes (id INTEGER);")
        XCTAssertThrowsError(try WhoopFoodFile.rows(at: other)) { XCTAssertEqual($0 as? WhoopFoodFile.Failure, .notWhoop) }

        let text = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).db")
        try Data(String(repeating: "not a database ", count: 100).utf8).write(to: text)
        defer { try? FileManager.default.removeItem(at: text) }
        XCTAssertThrowsError(try WhoopFoodFile.rows(at: text)) { XCTAssertEqual($0 as? WhoopFoodFile.Failure, .notWhoop) }
    }

    @MainActor
    func testAddingFromTheScreenSkipsFoodsAlreadyThere() throws {
        let file = try database("""
            CREATE TABLE food_def (key TEXT PRIMARY KEY, label TEXT NOT NULL, brand TEXT NOT NULL DEFAULT '',
              serving_g REAL, serving_label TEXT NOT NULL DEFAULT '', kcal_100 REAL, protein_g_100 REAL,
              carbs_g_100 REAL, fat_g_100 REAL, fibre_g_100 REAL, source TEXT NOT NULL DEFAULT 'manual',
              created_at INTEGER NOT NULL);
            INSERT INTO food_def VALUES ('k1', 'Rice', '', NULL, '', 130, 2.7, 28, 0.3, 0.4, 'manual', 1772352000000);
            INSERT INTO food_def VALUES ('k2', 'Lentils', '', NULL, '', 116, 9, 20, 0.4, 7.9, 'manual', 1772352000000);
            """)
        let container = try Persistence.makeContainer(inMemory: true)
        let data = ScreenData(container: container, storeError: nil)
        let first = try data.whoopFoodPlan(file)
        XCTAssertEqual(first.add.map(\.name), ["Lentils", "Rice"])
        XCTAssertTrue(data.addFoods(first.add))

        let again = try data.whoopFoodPlan(file)
        XCTAssertEqual(again.add, [])
        XCTAssertEqual(again.alreadyThere, 2, "importing twice adds nothing")
        XCTAssertEqual(try FoodLog(context: container.mainContext).foods().map(\.name), ["Lentils", "Rice"])
    }

    /// A SQLite file made from `sql`, removed after the test.
    private func database(_ sql: String) throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).db")
        var db: OpaquePointer?
        XCTAssertEqual(sqlite3_open(url.path, &db), SQLITE_OK)
        XCTAssertEqual(sqlite3_exec(db, sql, nil, nil, nil), SQLITE_OK, String(cString: sqlite3_errmsg(db)))
        sqlite3_close(db)
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
        return url
    }
}
