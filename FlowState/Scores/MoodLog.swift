import Foundation

/// One State of Mind logged in Apple Health (the Health or Mindfulness app, the Watch, or another
/// app): how pleasant it felt and the words chosen. FlowState only reads these; no feeling is
/// inferred. Pure.
struct MoodLog: Equatable, Codable {
    enum Kind: String, Codable {
        /// How the whole day felt.
        case daily
        /// How a moment felt.
        case momentary
    }

    /// Apple's seven steps from very unpleasant to very pleasant (`HKStateOfMind.ValenceClassification`).
    enum Feeling: Int, Codable, Comparable, CaseIterable {
        case veryUnpleasant = 1, unpleasant, slightlyUnpleasant, neutral, slightlyPleasant, pleasant, veryPleasant

        static func < (lhs: Feeling, rhs: Feeling) -> Bool { lhs.rawValue < rhs.rawValue }

        var words: String {
            switch self {
            case .veryUnpleasant: "Very unpleasant"
            case .unpleasant: "Unpleasant"
            case .slightlyUnpleasant: "Slightly unpleasant"
            case .neutral: "Neutral"
            case .slightlyPleasant: "Slightly pleasant"
            case .pleasant: "Pleasant"
            case .veryPleasant: "Very pleasant"
            }
        }
    }

    let time: Date
    let kind: Kind
    /// −1 (very unpleasant) to 1 (very pleasant), as logged.
    let valence: Double
    let feeling: Feeling
    /// The words chosen, lower case ("calm", "content").
    let labels: [String]

    /// Slightly unpleasant or worse.
    var isLow: Bool { feeling <= .slightlyUnpleasant }

    /// Apple's labels by raw value (`HKStateOfMind.Label`, 1 to 38).
    static let labelWords = [
        "amazed", "amused", "angry", "anxious", "ashamed", "brave", "calm", "content", "disappointed", "discouraged",
        "disgusted", "embarrassed", "excited", "frustrated", "grateful", "guilty", "happy", "hopeless", "irritated",
        "jealous", "joyful", "lonely", "passionate", "peaceful", "proud", "relieved", "sad", "scared", "stressed",
        "surprised", "worried", "annoyed", "confident", "drained", "hopeful", "indifferent", "overwhelmed", "satisfied",
    ]

    /// The word for one of Apple's labels; nil for one added after these.
    static func labelWord(_ rawValue: Int) -> String? {
        labelWords.indices.contains(rawValue - 1) ? labelWords[rawValue - 1] : nil
    }

    /// The log that speaks for a whole day: its daily mood when there is one, else its latest moment.
    static func deciding(_ logs: [MoodLog]) -> MoodLog? {
        logs.filter { $0.kind == .daily }.max { $0.time < $1.time } ?? logs.max { $0.time < $1.time }
    }
}
