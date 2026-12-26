import SwiftUI
import WidgetKit

/// FlowState's widget extension: Today on the home and lock screens, and the lift rest timer as a
/// Live Activity. CI adds it when packaging the IPA.
@main
struct FlowStateWidgets: WidgetBundle {
    var body: some Widget {
        TodayWidget()
        RestLiveActivity()
    }
}

/// The app's colours for the extension, which can't see the app's theme.
enum WidgetColors {
    static let page = Color(red: 0x12 / 255, green: 0x12 / 255, blue: 0x12 / 255)
    static let text2 = Color(red: 0xB7 / 255, green: 0xB7 / 255, blue: 0xBD / 255)
    static let recovery = Color(red: 0x7F / 255, green: 0xE0 / 255, blue: 0x8A / 255)
    static let strain = Color(red: 0xFF / 255, green: 0x8A / 255, blue: 0x4F / 255)
    static let sleep = Color(red: 0x9D / 255, green: 0x98 / 255, blue: 0xFF / 255)

    static func score(_ name: String) -> Color {
        switch name {
        case "Strain": strain
        case "Sleep": sleep
        default: recovery
        }
    }
}
