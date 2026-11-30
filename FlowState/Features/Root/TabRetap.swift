import SwiftUI

extension EnvironmentValues {
    /// Whether the page's tab is the one on screen; every tab stays alive behind it.
    @Entry var tabIsCurrent = true
    /// How often the page's tab was tapped while already on screen.
    @Entry var tabRetaps = 0
}

extension View {
    /// Tapping the tab you are on closes the pushed page, or scrolls the tab's own page to its top.
    @ViewBuilder
    func returnsOnRetap() -> some View {
        if DemoMode.scroll == nil { modifier(RetapScroll()) } else { self }
    }
}

private struct RetapScroll: ViewModifier {
    @Environment(\.tabRetaps) private var retaps
    @State private var position = ScrollPosition(edge: .top)

    func body(content: Content) -> some View {
        content
            .scrollPosition($position)
            .background { RetapClose() }
            .onChange(of: retaps) {
                withAnimation { position.scrollTo(edge: .top) }
            }
    }
}

private struct RetapClose: View {
    @Environment(\.tabRetaps) private var retaps
    @Environment(\.isPresented) private var isPresented
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Color.clear.onChange(of: retaps) {
            if isPresented { dismiss() }
        }
    }
}
