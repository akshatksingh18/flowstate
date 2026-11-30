import SwiftUI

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

/// The floating tab dock at the bottom of every page.
struct Dock: View {
    /// The room it takes above the home indicator; `dockPage` keeps a page's end clear of it.
    static let height: CGFloat = 64

    @Binding var selection: AppTab
    /// Called with the tab already shown when it is tapped again.
    let onRetap: (AppTab) -> Void

    var body: some View {
        HStack(spacing: 2) {
            ForEach(AppTab.allCases) { tab in
                let selected = tab == selection
                Button {
                    Haptics.tick()
                    if selected { onRetap(tab) } else { selection = tab }
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: tab.symbol).font(.system(size: 18, weight: .medium)).frame(height: 22)
                        Text(tab.rawValue).font(.system(size: 11, weight: .medium))
                    }
                    .foregroundStyle(selected ? Theme.accent : Theme.text2)
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .background(Capsule().fill(selected ? Theme.accent.opacity(0.14) : .clear))
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(tab.rawValue)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(6)
        .background(
            Capsule().fill(.ultraThinMaterial)
                .overlay(Capsule().fill(Theme.surface.opacity(0.6)))
                .overlay(Capsule().strokeBorder(Theme.edge, lineWidth: 1))
        )
        .padding(.horizontal, Theme.gutter)
        .padding(.bottom, 4)
        .frame(height: Self.height)
    }
}
