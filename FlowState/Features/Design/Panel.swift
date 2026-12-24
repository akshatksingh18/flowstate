import SwiftUI

/// A titled panel: the title outside, the body in a rounded surface, an optional footer below.
struct Panel<Content: View>: View {
    let title: String?
    let trailing: String?
    let footer: String?
    let flush: Bool
    let content: Content

    init(_ title: String? = nil, trailing: String? = nil, footer: String? = nil, flush: Bool = false, @ViewBuilder content: () -> Content) {
        self.title = title
        self.trailing = trailing
        self.footer = footer
        self.flush = flush
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if title != nil || trailing != nil {
                SideBySide(alignment: .firstTextBaseline) {
                    if let title {
                        Text(title).font(Theme.font(18, weight: .semibold)).accessibilityAddTraits(.isHeader)
                    }
                    SideGap()
                    if let trailing { Text(trailing).font(.caption).foregroundStyle(Theme.text2) }
                }
                .padding(.horizontal, 4)
            }
            VStack(alignment: .leading, spacing: 0) { content }
                .padding(.horizontal, 16)
                .padding(.vertical, flush ? 2 : 16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(PanelSurface())
            if let footer {
                Text(footer).font(.caption).foregroundStyle(Theme.text2)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 16)
            }
        }
    }
}

struct PanelSurface: View {
    var body: some View {
        RoundedRectangle(cornerRadius: Theme.corner, style: .continuous)
            .fill(Theme.surface)
    }
}

/// One line of a rows panel: label and detail on the left, an optional small chart, the value.
struct RowItem {
    var label: String
    var sub: String?
    var value: String?
    var unit: String?
    var emphasised: Bool
    /// The value's colour; the page's text colour when nil.
    var color: Color?
    var viz: AnyView?

    init(_ label: String, sub: String? = nil, value: String? = nil, unit: String? = nil, emphasised: Bool = false,
         color: Color? = nil, viz: AnyView? = nil) {
        self.label = label
        self.sub = sub
        self.value = value
        self.unit = unit
        self.emphasised = emphasised
        self.color = color
        self.viz = viz
    }
}

/// A panel of rows split by hairlines.
struct RowsPanel: View {
    let title: String?
    let trailing: String?
    let footer: String?
    let items: [RowItem]

    init(_ title: String?, trailing: String? = nil, footer: String? = nil, items: [RowItem]) {
        self.title = title
        self.trailing = trailing
        self.footer = footer
        self.items = items
    }

    var body: some View {
        Panel(title, trailing: trailing, footer: footer, flush: true) {
            ForEach(items.indices, id: \.self) { index in
                RowView(item: items[index])
                if index < items.count - 1 { Rectangle().fill(Theme.line).frame(height: 1) }
            }
        }
    }
}

struct RowView: View {
    /// A list row's own vertical inset would add to the padding below. A button or link around a
    /// row in a list sets this itself. The sides match iOS's own list rows.
    static let listInsets = EdgeInsets(top: 0, leading: 20, bottom: 0, trailing: 20)

    let item: RowItem

    var body: some View {
        SideBySide(spacing: 12) {
            VStack(alignment: .leading, spacing: 1) {
                Text(item.label).font(Theme.font(15, weight: item.emphasised ? .semibold : .regular))
                if let sub = item.sub {
                    Text(sub).font(Theme.font(13)).foregroundStyle(Theme.text2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let viz = item.viz { viz }
            if item.value != nil || item.unit != nil {
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    if let value = item.value { Text(value).font(Theme.number(15)).foregroundStyle(item.color ?? Theme.text) }
                    if let unit = item.unit { Text(unit).font(Theme.font(12)).foregroundStyle(Theme.text2) }
                }
                .lineLimit(1)
                .fixedSize()
            }
        }
        .padding(.vertical, 11)
        .frame(minHeight: 44)
        // A button around a row takes a tap anywhere on it, not only on its words.
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .listRowInsets(Self.listInsets)
    }
}

/// A score's big ring with its headline and explanation, on its family's poster at the top of a score page.
struct HeroPanel: View {
    /// The score's name, read before the value by VoiceOver.
    let name: String
    let fraction: Double
    let tone: Tone
    let text: String
    let unit: String?
    /// The score's band, as a symbol and a word.
    var tag: String?
    /// The poster's large symbol.
    let symbol: String
    let title: String
    let sub: String

    var body: some View {
        Poster(family: Family.of(tone), symbol: symbol) {
            VStack(spacing: 10) {
                ScoreRing(fraction: fraction, color: Theme.color(tone), size: 150, text: text, sub: unit, name: name)
                if let tag {
                    Text(tag).font(Theme.font(13, weight: .semibold)).foregroundStyle(Theme.color(tone))
                        .padding(.horizontal, 10).padding(.vertical, 4)
                        .background(Capsule().fill(Theme.color(tone).opacity(0.14)))
                }
                Text(title).font(Theme.font(17, weight: .semibold)).multilineTextAlignment(.center)
                Text(sub).font(Theme.font(13.5)).foregroundStyle(Theme.text2).multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
        }
    }
}
