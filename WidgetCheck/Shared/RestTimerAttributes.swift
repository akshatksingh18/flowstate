import ActivityKit
import Foundation

/// A test rest timer shown as a Live Activity on the lock screen and in the Dynamic Island.
struct RestTimerAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var started: Date
        var ends: Date
    }

    var label: String
}
