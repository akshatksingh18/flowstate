import ActivityKit
import Foundation

/// A lift session's rest as a Live Activity on the lock screen and in the Dynamic Island.
struct RestActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var started: Date
        var ends: Date
        /// The exercise of the next set.
        var next: String
    }

    /// The session's name, "Push A".
    var session: String
}
