import Observation

/// What a long press on the icon or a shortcut opens the app to do.
enum LaunchAction: Equatable {
    case usualMeal(MealSlot)
    case weight
    case session
    case moment
    case scan
    /// The add-food sheet with a meal already typed. It has no item on the icon's long press.
    case meal(String)

    /// The home-screen item's identifier.
    var type: String {
        switch self {
        case .usualMeal(let slot): "usual.\(slot.rawValue)"
        case .weight: "weight"
        case .session: "session"
        case .moment: "moment"
        case .scan: "scan"
        case .meal: "meal"
        }
    }

    init?(type: String) {
        let known: [LaunchAction] = MealSlot.allCases.map { .usualMeal($0) } + [.weight, .session, .scan, .moment]
        guard let found = known.first(where: { $0.type == type }) else { return nil }
        self = found
    }

    /// The tab it happens on.
    var tab: AppTab {
        switch self {
        case .usualMeal, .moment: .today
        case .weight: .body
        case .session: .train
        case .scan, .meal: .food
        }
    }
}

/// Carries a launch action from iOS to the page that does it.
@MainActor
@Observable
final class LaunchRequest {
    static let shared = LaunchRequest()

    /// Asked for and not yet seen by the root view, which shows its tab.
    var asked: LaunchAction? = DemoMode.page.flatMap(LaunchAction.init(type:))
    /// For the page now on screen, which clears it.
    var onScreen: LaunchAction?
}
