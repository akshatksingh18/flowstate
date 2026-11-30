import UIKit

/// The short vibrations that confirm what a tap did: something saved, something refused, a step
/// of a number, the end of a rest. Settings turns them off.
enum Haptics {
    static let key = "haptics"

    /// On until it is turned off.
    static func isOn(_ defaults: UserDefaults = .standard) -> Bool {
        defaults.object(forKey: key) as? Bool ?? true
    }

    @MainActor static func saved() { notify(.success) }

    @MainActor static func refused() { notify(.error) }

    @MainActor static func restEnded() { notify(.warning) }

    @MainActor static func tick() {
        guard isOn() else { return }
        UISelectionFeedbackGenerator().selectionChanged()
    }

    @MainActor private static func notify(_ type: UINotificationFeedbackGenerator.FeedbackType) {
        guard isOn() else { return }
        UINotificationFeedbackGenerator().notificationOccurred(type)
    }
}
