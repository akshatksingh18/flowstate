import UIKit

/// The app icon's long-press items: set when the app leaves the screen, and read when one is tapped.
@MainActor
enum QuickActionItems {
    static func refresh(_ data: ScreenData, now: Date = .now) {
        let unit = BodyProgress.displayUnit(data.weighIns(), preferred: data.preferences.massUnit)
        let last = data.weighIns().max { $0.measuredAt < $1.measuredAt }
            .map { "\(BodyModel.weight($0.kilograms, unit)) \(unit.rawValue)" }
        let items = QuickAction.items(usual: data.nextUsualMeal(now: now), lastWeight: last, lifts: data.lifts(),
                                      units: data.preferences.units, gentle: data.preferences.gentle)
        UIApplication.shared.shortcutItems = items.map {
            UIApplicationShortcutItem(type: $0.action.type, localizedTitle: $0.title, localizedSubtitle: $0.sub,
                                      icon: UIApplicationShortcutIcon(systemImageName: $0.symbol), userInfo: nil)
        }
    }

    /// Whether the item is one of the app's.
    @discardableResult
    static func open(_ item: UIApplicationShortcutItem) -> Bool {
        guard let action = LaunchAction(type: item.type) else { return false }
        LaunchRequest.shared.asked = action
        return true
    }
}

/// Receives a long-press item tapped while the app is running.
final class SceneDelegate: NSObject, UIWindowSceneDelegate {
    func windowScene(_ windowScene: UIWindowScene, performActionFor shortcutItem: UIApplicationShortcutItem,
                     completionHandler: @escaping (Bool) -> Void) {
        completionHandler(QuickActionItems.open(shortcutItem))
    }
}
