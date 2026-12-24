import SwiftUI
import UIKit

/// Sage surfaces and controls. Status bands and heart zones keep their semantic colours.
enum Theme {
    static let page = Color(hex: 0x090C09)
    static let surface = Color(hex: 0x151B15)
    static let surfaceHigh = Color(hex: 0x242D23)
    static let text = Color(hex: 0xF0F1E9)
    static let text2 = Color(hex: 0xACB6A9)
    static let line = Color(hex: 0xF0F1E9).opacity(0.08)
    static let track = Color(hex: 0x2A3229)
    static let edge = Color(hex: 0xF0F1E9).opacity(0.07)
    /// Controls: buttons, links and selection.
    static let accent = Color(hex: 0xB8D9AC)
    /// One colour per data family, the same on every page.
    static let recovery = Color(hex: 0xB8D9AC)
    static let strain = Color(hex: 0xA5C9AD)
    static let sleep = Color(hex: 0xB8D9AC)
    /// Muted marks behind a highlighted reading.
    static let quiet = Color(hex: 0xC3C0B6)
    /// Your usual range drawn behind a line.
    static let usualBand = Color(hex: 0xF0F1E9).opacity(0.08)
    static let food = Color(hex: 0xB8D9AC)
    static let heart = Color(hex: 0xE1BBAA)
    static let body = Color(hex: 0xB8D9AC)
    /// Recovery's bands, always beside a word and a symbol.
    static let green = Color(hex: 0xB8D9AC)
    static let yellow = Color(hex: 0xF6CD7B)
    static let red = Color(hex: 0xFF8B85)
    /// Heart-rate zones, easy to all-out, always beside a number and a word.
    static let zones = [Color(hex: 0x6B788C), Color(hex: 0x57A9CC), Color(hex: 0xE8C24A), Color(hex: 0xFF8C42), Color(hex: 0xFF4D5E)]

    static let corner: CGFloat = 18
    static let gutter: CGFloat = 20

    /// Reading text: `size` points at the standard text size, following the phone's.
    static func font(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        TextSize.font(size, weight: size >= 23 ? .regular : weight, design: size >= 23 ? .serif : .default)
    }

    static func display(_ size: CGFloat) -> Font {
        TextSize.font(size, weight: .regular, design: .serif)
    }

    /// Large figures use the serif face. Smaller readings use aligned system digits.
    static func number(_ size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        TextSize.font(size, weight: size >= 30 ? .regular : weight, design: size >= 30 ? .serif : .default).monospacedDigit()
    }

    /// A number inside a fixed shape or drawn at a fixed place.
    static func fixedNumber(_ size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight).monospacedDigit()
    }

    static func color(_ tone: Tone) -> Color {
        switch tone {
        case .band(.green): green
        case .band(.yellow): yellow
        case .band(.red): red
        case .recovery: recovery
        case .strain: strain
        case .sleep: sleep
        case .food: food
        case .heart: heart
        case .body: body
        case .muted: text2
        }
    }

    /// Navigation titles, the same on every page and sheet, over the page colour.
    @MainActor
    static func applyNavigationBar() {
        let appearance = UINavigationBarAppearance()
        appearance.configureWithTransparentBackground()
        let text = UIColor(Theme.text)
        appearance.largeTitleTextAttributes = [
            .font: UIFont(name: "Georgia", size: 34) ?? UIFont.systemFont(ofSize: 34), .foregroundColor: text,
        ]
        appearance.titleTextAttributes = [
            .font: UIFont.systemFont(ofSize: 17, weight: .semibold), .foregroundColor: text,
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

struct PageBackground: View {
    var body: some View {
        Theme.page.ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

extension View {
    /// Dark background, dark scheme, light text.
    func flowPage() -> some View {
        // A scroll view is only as wide as its content; the page always fills the screen.
        frame(maxWidth: .infinity)
            .background(PageBackground())
            .scrollContentBackground(.hidden)
            .preferredColorScheme(.dark)
            .foregroundStyle(Theme.text)
    }

    /// A tab's main page, or one pushed on it. Sheets use `flowPage`.
    func tabPage() -> some View {
        demoScroll().scrollsToStart().flowPage()
    }

    /// A list whose rows line up with the panels on other pages.
    func listGutter() -> some View {
        contentMargins(.horizontal, Theme.gutter, for: .scrollContent)
    }
}
