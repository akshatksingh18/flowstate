import SwiftUI
import WidgetKit

/// FlowState's widget extension: Today on the home and lock screens, and the lift rest timer as a
/// Live Activity. Only the widgets IPA carries it.
@main
struct FlowStateWidgets: WidgetBundle {
    var body: some Widget {
        TodayWidget()
        RestLiveActivity()
    }
}

/// The app's colours for the extension, which can't see the app's theme.
enum WidgetColors {
    static let page = Color(red: 0x1A / 255, green: 0x19 / 255, blue: 0x15 / 255)
    static let text2 = Color(red: 0xB7 / 255, green: 0xB5 / 255, blue: 0xA9 / 255)
    static let recovery = Color(red: 0xD9 / 255, green: 0x77 / 255, blue: 0x57 / 255)
    static let strain = Color(red: 0x87 / 255, green: 0xD5 / 255, blue: 0xB9 / 255)
    static let sleep = Color(red: 0x7B / 255, green: 0x93 / 255, blue: 0xFF / 255)

    static func score(_ name: String) -> Color {
        switch name {
        case "Strain": strain
        case "Sleep": sleep
        default: recovery
        }
    }
}
