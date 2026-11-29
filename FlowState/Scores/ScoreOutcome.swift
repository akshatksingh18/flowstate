import Foundation

/// What a score or estimate is waiting for; nothing is shown without enough data.
enum Waiting: Equatable {
    /// The day lacks something the score requires.
    case missing(String)
    /// A personal history is still filling.
    case calibrating(String, have: Int, need: Int)

    var text: String {
        switch self {
        case .missing(let what): "Needs \(what)"
        case .calibrating(let what, let have, let need): "\(what): \(have) of \(need)"
        }
    }
}

enum ScoreOutcome<Value: Equatable>: Equatable {
    case ready(Value)
    case waiting(Waiting)

    var value: Value? {
        if case .ready(let value) = self { return value }
        return nil
    }
}
