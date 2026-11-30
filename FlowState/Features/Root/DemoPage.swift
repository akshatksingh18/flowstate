import SwiftUI

/// What demo mode's launch arguments do to a page, for CI screenshots. Outside demo mode both
/// modifiers return the page unchanged.
extension View {
    /// `-FlowStatePage <name>` pushes `page` a second after this one draws, as a tap would.
    @ViewBuilder
    func demoPage<Page: View>(_ name: String, @ViewBuilder page: @escaping () -> Page) -> some View {
        if DemoMode.page == name { modifier(DemoPush(page: page)) } else { self }
    }

    /// `-FlowStateScroll end`, or a number of points, scrolls the page. A scroll can't pass a page's
    /// true end, so the shot shows whether the end clears the dock.
    @ViewBuilder
    func demoScroll() -> some View {
        if let target = DemoMode.scroll { modifier(DemoScroll(target: target)) } else { self }
    }
}

private struct DemoPush<Page: View>: ViewModifier {
    let page: () -> Page

    @State private var isPushed = false
    @State private var hasAppeared = false

    func body(content: Content) -> some View {
        content
            .navigationDestination(isPresented: $isPushed) { page().onAppear { hasAppeared = true } }
            .task {
                // A push made while the stack is still settling after launch can be lost, so it is
                // made again until the page shows.
                for _ in 0..<3 where !hasAppeared {
                    isPushed = false
                    try? await Task.sleep(for: .seconds(1))
                    if Task.isCancelled { return }
                    isPushed = true
                    try? await Task.sleep(for: .seconds(1))
                    if Task.isCancelled { return }
                }
            }
    }
}

private struct DemoScroll: ViewModifier {
    let target: DemoMode.Scroll

    @State private var position = ScrollPosition(edge: .top)

    func body(content: Content) -> some View {
        content
            .scrollPosition($position)
            .task {
                // Again once anything that loaded late has drawn.
                for _ in 0..<2 {
                    try? await Task.sleep(for: .seconds(1))
                    switch target {
                    case .end: position.scrollTo(edge: .bottom)
                    case .points(let y): position.scrollTo(y: y)
                    }
                }
            }
    }
}
