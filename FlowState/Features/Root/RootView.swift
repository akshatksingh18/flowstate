import SwiftUI

/// The app's root: the five tabs, kept alive so each keeps its place, and the dock. Settings and
/// diagnostics open from Today's gear.
struct RootView: View {
    let sync: HealthSync
    let data: ScreenData

    @State private var tab: AppTab = DemoMode.tab ?? .today

    var body: some View {
        ZStack {
            ForEach(AppTab.allCases) { page in
                content(page)
                    .opacity(page == tab ? 1 : 0)
                    .allowsHitTesting(page == tab)
                    .accessibilityHidden(page != tab)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { Dock(selection: $tab) }
        .preferredColorScheme(.dark)
    }

    @ViewBuilder
    private func content(_ page: AppTab) -> some View {
        switch page {
        case .today: TodayView(sync: sync, data: data)
        case .train: TrainView(sync: sync, data: data)
        case .food: FoodView(sync: sync, data: data)
        case .body: BodyView(sync: sync, data: data)
        case .trends: TrendsView(sync: sync, data: data)
        }
    }
}
