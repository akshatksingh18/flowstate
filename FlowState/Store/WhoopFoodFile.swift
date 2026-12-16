import Foundation
import SQLite3

/// Reads the saved foods out of a WHOOP database export, a SQLite file, without changing it.
enum WhoopFoodFile {
    /// One saved food as the export stores it, nutrients per 100 of its unit.
    struct Row: Equatable {
        var key: String
        var name: String
        var brand = ""
        var category = ""
        /// "g", "ml" or a unit of the food's own ("link"); the nutrients are per 100 of it.
        var unit = "g"
        var servingAmount: Double?
        var servingLabel = ""
        /// Up to two named measures as JSON, `[{"l": "scoop", "a": 29, "n": 2}]`: one of `l` is `a` of the
        /// food's unit, and `n` is the count it was typed with off the label.
        var measures = ""
        var energy: Double?
        var protein: Double?
        var carbs: Double?
        var fat: Double?
        var fiber: Double?
        /// "manual", "verified", "barcode" and so on.
        var source = "manual"
        var createdAt: Date?
    }

    enum Failure: LocalizedError, Equatable {
        case notWhoop
        case unreadable(String)

        var errorDescription: String? {
            switch self {
            case .notWhoop: "That file isn't a WHOOP database export. In WHOOP: Settings, Your data, Export the database."
            case let .unreadable(reason): "That file couldn't be read: \(reason)"
            }
        }
    }

    /// The export's columns, oldest first; later ones may be missing from older exports.
    private static let columns = ["key", "label", "brand", "category", "unit", "serving_g", "serving_label",
                                  "kcal_100", "protein_g_100", "carbs_g_100", "fat_g_100", "fibre_g_100",
                                  "source", "created_at", "measures_json"]

    /// Every saved food in the file. Reads a private copy, so the picked file is never locked.
    static func rows(at url: URL) throws -> [Row] {
        let copy = FileManager.default.temporaryDirectory.appendingPathComponent("whoop-\(UUID().uuidString).db")
        do {
            try FileManager.default.copyItem(at: url, to: copy)
        } catch {
            throw Failure.unreadable(error.localizedDescription)
        }
        defer { try? FileManager.default.removeItem(at: copy) }

        var db: OpaquePointer?
        guard sqlite3_open_v2(copy.path, &db, SQLITE_OPEN_READONLY, nil) == SQLITE_OK, let db else {
            let reason = db.map { String(cString: sqlite3_errmsg($0)) } ?? "it didn't open"
            sqlite3_close(db)
            throw Failure.unreadable(reason)
        }
        defer { sqlite3_close(db) }

        let present = try tableColumns(db)
        guard present.contains("key"), present.contains("label") else { throw Failure.notWhoop }
        let select = columns.map { present.contains($0) ? $0 : "NULL" }.joined(separator: ", ")
        var rows: [Row] = []
        try query(db, "SELECT \(select) FROM food_def") { statement in
            func text(_ index: Int32) -> String {
                sqlite3_column_text(statement, index).map { String(cString: $0) } ?? ""
            }
            func number(_ index: Int32) -> Double? {
                sqlite3_column_type(statement, index) == SQLITE_NULL ? nil : sqlite3_column_double(statement, index)
            }
            rows.append(Row(
                key: text(0), name: text(1), brand: text(2), category: text(3),
                unit: text(4).isEmpty ? "g" : text(4), servingAmount: number(5), servingLabel: text(6),
                energy: number(7), protein: number(8), carbs: number(9), fat: number(10), fiber: number(11),
                measures: text(14), source: text(12),
                createdAt: number(13).map { Date(timeIntervalSince1970: $0 / 1000) }))
        }
        return rows
    }

    private static func tableColumns(_ db: OpaquePointer) throws -> Set<String> {
        var names = Set<String>()
        try query(db, "PRAGMA table_info(food_def)") { statement in
            if let name = sqlite3_column_text(statement, 1) { names.insert(String(cString: name)) }
        }
        return names
    }

    private static func query(_ db: OpaquePointer, _ sql: String, row: (OpaquePointer) -> Void) throws {
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK, let statement else {
            let code = sqlite3_errcode(db)
            sqlite3_finalize(statement)
            // Any file opens; one that isn't SQLite fails here.
            if code == SQLITE_NOTADB { throw Failure.notWhoop }
            throw Failure.unreadable(String(cString: sqlite3_errmsg(db)))
        }
        defer { sqlite3_finalize(statement) }
        while true {
            switch sqlite3_step(statement) {
            case SQLITE_ROW: row(statement)
            case SQLITE_DONE: return
            default: throw Failure.unreadable(String(cString: sqlite3_errmsg(db)))
            }
        }
    }
}
