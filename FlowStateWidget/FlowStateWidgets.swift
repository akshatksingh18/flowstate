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
    static let page = Color(red: 0x09 / 255, green: 0x0C / 255, blue: 0x09 / 255)
    static let text2 = Color(red: 0xAC / 255, green: 0xB6 / 255, blue: 0xA9 / 255)
    static let recovery = Color(red: 0xB8 / 255, green: 0xD9 / 255, blue: 0xAC / 255)
    static let strain = Color(red: 0xA5 / 255, green: 0xC9 / 255, blue: 0xAD / 255)
    static let sleep = recovery

    static func score(_ name: String) -> Color {
        switch name {
        case "Strain": strain
        case "Sleep": sleep
        default: recovery
        }
    }
}
