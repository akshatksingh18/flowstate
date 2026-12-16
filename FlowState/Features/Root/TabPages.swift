import SwiftUI

/// Which tab is on screen and the pages pushed on each. Tapping any tab shows its main page:
/// leaving a tab closes its pushed pages, and tapping the tab you are on closes them too, or sends
/// its main page back to its start when none is open.
struct TabPages {
    private(set) var current: AppTab
    private var paths: [AppTab: NavigationPath] = [:]
    private var starts: [AppTab: Int] = [:]

    init(current: AppTab) {
        self.current = current
    }

    /// The pages pushed on `tab`.
    subscript(tab: AppTab) -> NavigationPath {
        get { paths[tab] ?? NavigationPath() }
        set { paths[tab] = newValue }
    }

    /// How often `tab` was tapped while its main page was showing.
    func starts(_ tab: AppTab) -> Int {
        starts[tab, default: 0]
    }

    mutating func tap(_ tab: AppTab) {
        if tab != current {
            self[current] = NavigationPath()
            current = tab
        } else if self[tab].isEmpty {
            starts[tab, default: 0] += 1
        } else {
            self[tab] = NavigationPath()
        }
    }

    /// Shows `tab`'s main page from anywhere.
    mutating func open(_ tab: AppTab) {
        if tab != current { tap(tab) }
        self[tab] = NavigationPath()
    }
}

extension EnvironmentValues {
    /// Whether the page's tab is the one on screen; the others stay alive behind it.
    @Entry var tabIsCurrent = true
    /// Changes when the tab is tapped while its main page is showing.
    @Entry var tabStarts = 0
    /// Opens Train on Lifts, and the running session full screen when there is one. A plain key, not
    /// `@Entry`, which warns that a closure can't be compared; dependents update as before.
    var openLifts: () -> Void {
        get { self[OpenLiftsKey.self] }
        set { self[OpenLiftsKey.self] = newValue }
    }
}

private struct OpenLiftsKey: EnvironmentKey {
    static var defaultValue: () -> Void { {} }
}

extension View {
    /// Tapping the tab whose main page is showing scrolls it to the top; not in a demo scroll, which
    /// sets the position itself. The check is inside the modifier (DemoPage.swift says why).
    func scrollsToStart() -> some View {
        modifier(StartScroll(isOn: DemoMode.scroll == nil))
    }
}

private struct StartScroll: ViewModifier {
    let isOn: Bool
    @Environment(\.tabStarts) private var starts
    @State private var position = ScrollPosition(edge: .top)

    @ViewBuilder
    func body(content: Content) -> some View {
        if isOn { scrolling(content) } else { content }
    }

    private func scrolling(_ content: Content) -> some View {
        content
            .scrollPosition($position)
            .onChange(of: starts) {
                withAnimation { position.scrollTo(edge: .top) }
            }
    }
}
