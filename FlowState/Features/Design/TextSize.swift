import SwiftUI

/// Apple's text styles and their standard sizes. A size that follows the phone's text size is the
/// nearest style, scaled to the exact size wanted at the standard setting.
enum TextSize {
    static let styles: [(style: Font.TextStyle, size: CGFloat)] = [
        (.caption2, 11), (.caption, 12), (.footnote, 13), (.subheadline, 15), (.callout, 16), (.body, 17),
        (.title3, 20), (.title2, 22), (.title, 28), (.largeTitle, 34),
    ]
    /// The largest setting the pages lay out for, about twice the standard size.
    static let largest = DynamicTypeSize.accessibility2
    /// Charts keep their labels at the standard size, so dates and values never run together.
    static let largestInCharts = DynamicTypeSize.large
    /// The largest setting for tables and rows of rings, which can't stack.
    static let largestInTables = DynamicTypeSize.xxxLarge

    static func nearest(_ size: CGFloat) -> (style: Font.TextStyle, size: CGFloat) {
        styles.min { abs($0.size - size) < abs($1.size - size) } ?? (.body, 17)
    }

    static func font(_ size: CGFloat, weight: Font.Weight, design: Font.Design) -> Font {
        let near = nearest(size)
        return Font.system(near.style, design: design, weight: weight).leading(.tight).scaled(by: size / near.size)
    }
}

/// Side by side, or stacked once the phone's text is at `from` or larger.
struct SideBySide<Content: View>: View {
    var alignment: VerticalAlignment = .center
    var spacing: CGFloat?
    var from = DynamicTypeSize.accessibility1
    @ViewBuilder let content: Content

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize >= from
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(alignment: alignment, spacing: spacing))
        layout { content }
    }
}

/// The gap between the two sides of a `SideBySide`; nothing once they stack.
struct SideGap: View {
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if !typeSize.isAccessibilitySize { Spacer(minLength: 8) }
    }
}
