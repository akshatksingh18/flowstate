import SwiftUI
import UIKit

/// The accepted look (design.md, Look): near-black cards on a cocoa page, flat, one terracotta
/// accent, SF Pro throughout with even-width digits in numbers.
enum Theme {
    static let page = Color(hex: 0x2D2521)
    static let surface = Color(hex: 0x1A1915)
    static let surfaceHigh = Color(hex: 0x1E1D19)
    static let text = Color(hex: 0xFAF9F5)
    static let text2 = Color(hex: 0xB7B5A9)
    static let line = Color(hex: 0xFAF9F5).opacity(0.08)
    static let track = Color(hex: 0x33322E)
    static let edge = Color(hex: 0xFAF9F5).opacity(0.07)
    /// Controls: buttons, links and selection.
    static let accent = Color(hex: 0xD97757)
    /// One colour per data family, the same on every page.
    static let recovery = Color(hex: 0xD97757)
    static let strain = Color(hex: 0x87D5B9)
    static let sleep = Color(hex: 0x7B93FF)
    /// A score's line where Recovery leads and the others sit back.
    static let quiet = Color(hex: 0xC3C0B6)
    /// Your usual range drawn behind a line.
    static let usualBand = Color(hex: 0xFAF9F5).opacity(0.08)
    static let food = Color(hex: 0x4CC9F0)
    static let heart = Color(hex: 0xFF7AB6)
    static let body = Color(hex: 0xD9B88F)
    /// Recovery's bands, always beside a word and a symbol.
    static let green = Color(hex: 0x2EE59D)
    static let yellow = Color(hex: 0xFFC23D)
    static let red = Color(hex: 0xFF5C5C)
    /// Heart-rate zones, easy to all-out, always beside a number and a word.
    static let zones = [Color(hex: 0x6B788C), Color(hex: 0x57A9CC), Color(hex: 0xE8C24A), Color(hex: 0xFF8C42), Color(hex: 0xFF4D5E)]

    static let corner: CGFloat = 16
    static let gutter: CGFloat = 16

    /// Reading text: `size` points at the standard text size, following the phone's.
    static func font(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        TextSize.font(size, weight: weight, design: .default)
    }

    /// Numbers: SF Pro with even-width digits, so columns line up and . , / : × stay narrow;
    /// following the phone's size.
    static func number(_ size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        TextSize.font(size, weight: weight, design: .default).monospacedDigit()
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

    /// Navigation titles in SF Pro, the same on every page and sheet, over the page colour.
    @MainActor
    static func applyNavigationBar() {
        let appearance = UINavigationBarAppearance()
        appearance.configureWithTransparentBackground()
        let text = UIColor(Theme.text)
        appearance.largeTitleTextAttributes = [
            .font: UIFont.systemFont(ofSize: 32, weight: .bold), .foregroundColor: text,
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

/// The page background: flat cocoa, fixed behind the scroll.
struct PageBackground: View {
    var body: some View {
        Theme.page.ignoresSafeArea().accessibilityHidden(true)
    }
}

extension View {
    /// The accepted page: cocoa behind, dark scheme, light text.
    func flowPage() -> some View {
        background(PageBackground())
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
