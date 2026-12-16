import SwiftUI

/// What demo mode's launch arguments do to a page, for CI screenshots. Outside demo mode both
/// modifiers leave the page as it is.
///
/// The demo check sits inside each modifier, never as `if … { modifier(…) } else { self }` here:
/// that form holds `Self` twice, so each call doubles the page's type. Today's 13 demo pages made
/// a type iOS took over 15 seconds to resolve at launch, and it killed the app (build 78).
extension View {
    /// `-FlowStatePage <name>` pushes `page` a second after this one draws, as a tap would.
    func demoPage<Page: View>(_ name: String, @ViewBuilder page: @escaping () -> Page) -> some View {
        modifier(DemoPush(name: name, page: page))
    }

    /// `-FlowStateScroll end`, or a number of points, scrolls the page; a marker name is left to
    /// the page that has it. A scroll can't pass a page's
    /// true end, so the shot shows whether the end clears the tab bar.
    func demoScroll() -> some View {
        modifier(DemoScroll(target: DemoMode.scroll))
    }
}

private struct DemoPush<Page: View>: ViewModifier {
    let name: String
    let page: () -> Page

    @State private var isPushed = false
    @State private var hasAppeared = false

    @ViewBuilder
    func body(content: Content) -> some View {
        if DemoMode.page == name { pushing(content) } else { content }
    }

    private func pushing(_ content: Content) -> some View {
        content
            .navigationDestination(isPresented: $isPushed) { page().onAppear { hasAppeared = true } }
            .task {
                // A push already set at launch left the simulator on the launch screen, and one made
                // while the stack is still settling can be lost, so it is made again until the page
                // shows. Each push gets 3 seconds: taking one back on a slow simulator loses it too.
                if hasAppeared { return }
                DemoReady.shared.begin()
                defer { DemoReady.shared.end() }
                for _ in 0..<3 {
                    isPushed = false
                    try? await Task.sleep(for: .seconds(1))
                    if Task.isCancelled { return }
                    isPushed = true
                    for _ in 0..<12 where !hasAppeared {
                        try? await Task.sleep(for: .milliseconds(250))
                        if Task.isCancelled { return }
                    }
                    if hasAppeared { return }
                }
            }
    }
}

private struct DemoScroll: ViewModifier {
    let target: DemoMode.Scroll?

    @State private var position = ScrollPosition(edge: .top)

    @ViewBuilder
    func body(content: Content) -> some View {
        if let target { scrolling(content, to: target) } else { content }
    }

    private func scrolling(_ content: Content, to target: DemoMode.Scroll) -> some View {
        content
            .scrollPosition($position)
            .task {
                DemoReady.shared.begin()
                defer { DemoReady.shared.end() }
                // Again once anything that loaded late has drawn.
                for _ in 0..<2 {
                    try? await Task.sleep(for: .seconds(1))
                    switch target {
                    case .end: position.scrollTo(edge: .bottom)
                    case .points(let y): position.scrollTo(y: y)
                    case .marker: return // the page scrolls to its own marker
                    }
                }
            }
    }
}

/// When a demo launch has settled, for CI's screenshot script: no demo push or scroll running, and
/// none for 2 seconds, so a sheet or page opened at launch has drawn too. It then writes
/// `tmp/demo-ready` in the app's container; the script waits for that file instead of a fixed time,
/// and falls back to the fixed time if it never comes. The file says how long the demo data took
/// to build and how long the launch took to settle after the first screen, for the script's log.
@MainActor
final class DemoReady {
    static let shared = DemoReady()

    private(set) var running = 0
    /// How long the demo store took to build, in seconds.
    var seedSeconds: Double?
    private var lastChange = Date.now
    private var written = false

    nonisolated static var file: URL { FileManager.default.temporaryDirectory.appendingPathComponent("demo-ready") }

    func begin() {
        running += 1
        lastChange = .now
    }

    func end() {
        running = max(0, running - 1)
        lastChange = .now
    }

    /// Writes `file` once nothing has run for `quiet` seconds; outside demo mode, nothing.
    func watch(isOn: Bool = DemoMode.isOn, file: URL = DemoReady.file, quiet: TimeInterval = 2) async {
        guard isOn, !written else { return }
        if running == 0 { lastChange = .now }
        let started = Date.now
        while !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(250))
            guard running == 0, Date.now.timeIntervalSince(lastChange) >= quiet else { continue }
            do {
                let seed = seedSeconds.map { String(format: "%.1f", $0) } ?? "?"
                let settle = String(format: "%.1f", Date.now.timeIntervalSince(started))
                try Data("seed \(seed)s, settle \(settle)s".utf8).write(to: file)
                written = true
            } catch {
                print("Demo: could not mark the launch ready: \(error.localizedDescription)")
            }
            return
        }
    }
}
