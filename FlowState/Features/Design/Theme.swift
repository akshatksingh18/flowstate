import SwiftUI
import UIKit

/// Near-black pages with one bright colour per kind of data. Each colour that changes on a poster
/// has its poster version second (`posterInk`).
enum Theme {
    static let page = Color(hex: 0x121212)
    static let surface = ink(0x1F1F21, poster: 0x000000, 0.22)
    static let surfaceHigh = ink(0x2D2D31, poster: 0x000000, 0.28)
    static let text = Color.white
    static let text2 = ink(0xB7B7BD, poster: 0xFFFFFF, 0.93)
    static let line = Color.white.opacity(0.1)
    static let track = ink(0x3A3A3F, poster: 0x000000, 0.3)
    static let edge = Color.white.opacity(0.08)
    /// Today's colour, and controls that belong to no tab: buttons, links and selection.
    static let accent = family(.today)
    /// One colour per data family, the same on every page.
    static let recovery = family(.today)
    static let strain = family(.train)
    static let train = family(.train)
    static let sleep = family(.sleep)
    static let food = family(.food)
    static let heart = family(.heart)
    static let body = family(.body)
    static let trends = family(.trends)
    static let water = family(.water)
    /// Muted marks behind a highlighted reading.
    static let quiet = Color(hex: 0xC3C3C8)
    /// Your usual range drawn behind a line.
    static let usualBand = Color.white.opacity(0.1)
    /// Recovery's bands, always beside a word and a symbol.
    static let green = family(.today)
    static let yellow = ink(0xFFD35C, poster: 0xFFFFFF, 1)
    static let red = ink(0xFF8B85, poster: 0xFFFFFF, 1)
    /// Heart-rate zones, easy to all-out, always beside a number and a word.
    static let zones = [Color(hex: 0x6B788C), Color(hex: 0x57A9CC), Color(hex: 0xE8C24A), Color(hex: 0xFF8C42), Color(hex: 0xFF4D5E)]

    static let corner: CGFloat = 18
    static let posterCorner: CGFloat = 22
    static let gutter: CGFloat = 20

    /// Reading text: `size` points at the standard text size, following the phone's.
    static func font(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        TextSize.font(size, weight: size >= 23 ? .bold : weight, design: .default)
    }

    static func display(_ size: CGFloat) -> Font {
        TextSize.font(size, weight: .bold, design: .default)
    }

    /// Large figures are bold; every reading uses aligned digits.
    static func number(_ size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        TextSize.font(size, weight: size >= 30 ? .bold : weight, design: .default).monospacedDigit()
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
        case .trends: trends
        case .water: water
        case .muted: text2
        }
    }

    private static func family(_ family: Family) -> Color { ink(family.hexes.bright, poster: 0xFFFFFF, 1) }

    /// A colour on the dark page, and its version on a poster.
    private static func ink(_ page: UInt32, poster: UInt32, _ opacity: Double) -> Color {
        let onPage = UIColor(Color(hex: page)), onPoster = UIColor(Color(hex: poster).opacity(opacity))
        return Color(uiColor: UIColor { $0.userInterfaceStyle == .light ? onPoster : onPage })
    }

    /// Navigation titles, the same on every page and sheet, over the page colour.
    @MainActor
    static func applyNavigationBar() {
        let appearance = UINavigationBarAppearance()
        appearance.configureWithTransparentBackground()
        let text = UIColor(Theme.text)
        appearance.largeTitleTextAttributes = [
            .font: UIFont.systemFont(ofSize: 34, weight: .bold), .foregroundColor: text,
        ]
        appearance.titleTextAttributes = [
            .font: UIFont.systemFont(ofSize: 17, weight: .semibold), .foregroundColor: text,
        ]
        let bar = UINavigationBar.appearance()
        bar.standardAppearance = appearance
        bar.scrollEdgeAppearance = appearance
        bar.compactAppearance = appearance
        bar.tintColor = text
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
            .pageInk()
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
