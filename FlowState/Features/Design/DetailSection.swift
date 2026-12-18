import SwiftUI

/// An inline detail row. The label remains a single tap target, separate from the controls it reveals.
struct DetailSection<Content: View>: View {
    let title: String
    let symbol: String
    let content: () -> Content

    @State private var open: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(_ title: String, symbol: String, expanded: Bool = false, @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.symbol = symbol
        self.content = content
        _open = State(initialValue: expanded)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button {
                withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) { open.toggle() }
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: symbol).frame(width: 22).foregroundStyle(Theme.accent)
                    Text(title).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.down")
                        .font(Theme.font(12, weight: .semibold))
                        .rotationEffect(.degrees(open ? 180 : 0))
                        .foregroundStyle(Theme.text2)
                }
                .font(Theme.font(15, weight: .medium))
                .frame(minHeight: 46)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(title)
            .accessibilityValue(open ? "Expanded" : "Collapsed")
            if open {
                VStack(alignment: .leading, spacing: 16) { content() }
                    .padding(.bottom, 8)
            }
        }
    }
}

/// The same labelled shortcuts on the main pages, stacked for large text.
struct QuickActionButton: View {
    let title: String
    let symbol: String
    let action: () -> Void
    @Environment(\.dynamicTypeSize) private var size

    var body: some View {
        Button(action: action) {
            let layout = size >= .xxLarge ? AnyLayout(HStackLayout(spacing: 10)) : AnyLayout(VStackLayout(spacing: 7))
            layout {
                Image(systemName: symbol).font(Theme.font(19, weight: .medium)).foregroundStyle(Theme.accent)
                Text(title).font(Theme.font(14, weight: .semibold)).fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 6)
            .frame(maxWidth: .infinity, minHeight: size >= .xxLarge ? 52 : 76)
            .background(PanelSurface())
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }
}
