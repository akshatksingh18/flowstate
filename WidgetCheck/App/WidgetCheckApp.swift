import SwiftUI

/// A throwaway app that asks one question: does a WidgetKit extension, its App Group and a
/// Live Activity survive free signing? It has its own bundle ID, so it never replaces FlowState.
@main
struct WidgetCheckApp: App {
    var body: some Scene {
        WindowGroup {
            CheckView()
        }
    }
}
