import SwiftUI
import UIKit

/// The app's root: the five tabs, kept alive behind each other, and the dock. Settings and
/// diagnostics open from Today's gear.
struct RootView: View {
    let sync: HealthSync
    let data: ScreenData

    @State private var keyboardShown = false
    @State private var pages = TabPages(current: DemoMode.tab ?? .today)

    var body: some View {
        ZStack {
            ForEach(AppTab.allCases) { page in
                content(page)
                    .environment(\.tabIsCurrent, page == pages.current)
                    .environment(\.tabStarts, pages.starts(page))
                    .environment(\.keyboardShown, keyboardShown)
                    .opacity(page == pages.current ? 1 : 0)
                    .allowsHitTesting(page == pages.current)
                    .accessibilityHidden(page != pages.current)
            }
        }
        .overlay(alignment: .bottom) {
            if !keyboardShown { Dock(selection: pages.current) { pages.tap($0) } }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in keyboardShown = true }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in keyboardShown = false }
        .preferredColorScheme(.dark)
    }

    @ViewBuilder
    private func content(_ page: AppTab) -> some View {
        switch page {
        case .today: TodayView(sync: sync, data: data, path: $pages[page])
        case .train: TrainView(sync: sync, data: data, path: $pages[page])
        case .food: FoodView(sync: sync, data: data, path: $pages[page])
        case .body: BodyView(sync: sync, data: data, path: $pages[page])
        case .trends: TrendsView(sync: sync, data: data, path: $pages[page])
        }
    }
}
