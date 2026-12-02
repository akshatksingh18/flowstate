import Foundation

/// Akshat's own note on an exercise (seat height, grip, how a joint felt), one per name, shown
/// whenever it comes up in any workout.
struct ExerciseNote: StoredValue {
    static let kind = "exerciseNote"
    static let maxLength = 200

    let id: UUID
    /// As first written; matched by `LiftName.key`.
    var name: String
    var text: String
    var updatedAt: Date

    var date: Date { updatedAt }

    init(id: UUID = UUID(), name: String, text: String, updatedAt: Date = .now) {
        self.id = id
        self.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        self.text = String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(Self.maxLength))
        self.updatedAt = updatedAt
    }
}
