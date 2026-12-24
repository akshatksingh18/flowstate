import SwiftUI

/// A page with its own big heading: the bar takes the name once that heading has scrolled under it,
/// which also gives the bar iOS's blur over the content.
private struct ScrolledTitle: ViewModifier {
    let title: String
    @State private var isScrolled = false

    func body(content: Content) -> some View {
        content
            .onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y + $0.contentInsets.top > 24 } action: { _, scrolled in
                isScrolled = scrolled
            }
            .navigationTitle(isScrolled ? title : "")
    }
}

extension View {
    func scrolledTitle(_ title: String) -> some View {
        modifier(ScrolledTitle(title: title))
    }
}
