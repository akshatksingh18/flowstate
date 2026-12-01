import Foundation

/// The app's five tabs.
enum AppTab: String, CaseIterable, Identifiable {
    case today = "Today"
    case train = "Train"
    case food = "Food"
    case body = "Body"
    case trends = "Trends"

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .today: "sun.max"
        case .train: "dumbbell"
        case .food: "fork.knife"
        case .body: "figure"
        case .trends: "chart.line.uptrend.xyaxis"
        }
    }
}
