import SwiftUI
import UIKit

/// The accepted look (architecture.md, Design): Jewel black panels on a colour mesh, flat, with
/// monospaced numbers and titles.
enum Theme {
    static let page = Color(hex: 0x000000)
    static let surface = Color(hex: 0x111214)
    static let surfaceHigh = Color(hex: 0x18191C)
    static let text = Color(hex: 0xF5F5F5)
    static let text2 = Color(hex: 0xA0A3A8)
    static let line = Color.white.opacity(0.09)
    static let track = Color(hex: 0x25272B)
    static let edge = Color.white.opacity(0.07)
    static let accent = Color(hex: 0x2EE59D)
    static let recovery = Color(hex: 0x2EE59D)
    static let strain = Color(hex: 0xFF6B3D)
    static let sleep = Color(hex: 0x7B93FF)
    static let green = Color(hex: 0x2EE59D)
    static let yellow = Color(hex: 0xFFC23D)
    static let red = Color(hex: 0xFF5C5C)

    static let corner: CGFloat = 26
    static let gutter: CGFloat = 16

    /// Numbers and titles: the monospaced system face with tabular digits.
    static func number(_ size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight, design: .monospaced).monospacedDigit()
    }

    static func color(_ tone: Tone) -> Color {
        switch tone {
        case .band(.green): green
        case .band(.yellow): yellow
        case .band(.red): red
        case .recovery: recovery
        case .strain: strain
        case .sleep: sleep
        case .accent: accent
        case .muted: text2
        }
    }

    /// Navigation titles in the mono face, over the mesh.
    @MainActor
    static func applyNavigationBar() {
        let appearance = UINavigationBarAppearance()
        appearance.configureWithTransparentBackground()
        let text = UIColor(Theme.text)
        appearance.largeTitleTextAttributes = [
            .font: UIFont.monospacedSystemFont(ofSize: 32, weight: .bold), .foregroundColor: text,
        ]
        appearance.titleTextAttributes = [
            .font: UIFont.monospacedSystemFont(ofSize: 17, weight: .semibold), .foregroundColor: text,
        ]
        let bar = UINavigationBar.appearance()
        bar.standardAppearance = appearance
        bar.scrollEdgeAppearance = appearance
        bar.compactAppearance = appearance
        bar.tintColor = UIColor(Theme.accent)
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}

/// The page background: emerald and periwinkle washes on black, fixed behind the scroll.
struct MeshBackground: View {
    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let height = geometry.size.height
            ZStack {
                Theme.page
                wash(Theme.accent, 0.40, at: CGPoint(x: 0, y: 0), radii: CGSize(width: width * 1.1, height: height * 0.55), stop: 0.62)
                wash(Theme.sleep, 0.36, at: CGPoint(x: width, y: height * 0.3), radii: CGSize(width: width * 0.9, height: height * 0.45), stop: 0.66)
                wash(Theme.sleep, 0.22, at: CGPoint(x: width * 0.1, y: height * 0.7), radii: CGSize(width: width, height: height * 0.4), stop: 0.70)
                wash(Theme.accent, 0.26, at: CGPoint(x: width, y: height * 0.95), radii: CGSize(width: width, height: height * 0.4), stop: 0.70)
            }
            .drawingGroup()
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    /// An elliptical wash: a circle of radius `radii.width` squashed to `radii.height`, fading to
    /// clear at `stop` of the radius.
    private func wash(_ color: Color, _ opacity: Double, at center: CGPoint, radii: CGSize, stop: Double) -> some View {
        RadialGradient(
            colors: [color.opacity(opacity), color.opacity(0)],
            center: .center, startRadius: 0, endRadius: max(1, radii.width * stop)
        )
        .frame(width: radii.width * 2, height: radii.width * 2)
        .scaleEffect(x: 1, y: radii.height / max(1, radii.width))
        .position(center)
    }
}

extension View {
    /// The accepted page: mesh behind, dark scheme, light text.
    func flowPage() -> some View {
        background(MeshBackground())
            .scrollContentBackground(.hidden)
            .preferredColorScheme(.dark)
            .foregroundStyle(Theme.text)
    }

    /// A page shown above the dock, so its content scrolls clear of it. Each page sets this itself:
    /// an inset around a `NavigationStack` doesn't reach the pages inside. Sheets use `flowPage`.
    func dockPage() -> some View {
        modifier(DockPage())
    }

    /// A list whose rows line up with the panels on other pages.
    func listGutter() -> some View {
        contentMargins(.horizontal, Theme.gutter, for: .scrollContent)
    }
}

/// Leaves room for the dock, except while the keyboard covers its place.
private struct DockPage: ViewModifier {
    @Environment(\.keyboardShown) private var keyboardShown

    func body(content: Content) -> some View {
        content.safeAreaPadding(.bottom, keyboardShown ? 0 : Dock.height).demoScroll().scrollsToStart().flowPage()
    }
}
