import SwiftUI

/// What a shared workout image shows: a title, a run's route and headline numbers, or a lift
/// session's exercises, and a line underneath. Pure; `ShareCardView` draws it.
struct ShareCard: Equatable {
    struct Number: Equatable {
        let value: String
        let label: String
    }

    struct Line: Equatable {
        let label: String
        let value: String
    }

    /// Lines past this many fold into "and 3 more".
    static let maximumLines = 6

    let title: String
    var numbers: [Number] = []
    var lines: [Line] = []
    var foot: String = ""
    var route: [RoutePoint] = []
    var routeShares: [Double] = []

    func sharing(details: Bool, map: Bool) -> ShareCard {
        ShareCard(title: title, numbers: details ? numbers : [], lines: details ? lines : [], foot: details ? foot : "",
                  route: map ? route : [], routeShares: map ? routeShares : [])
    }
}

/// The image itself, in the app's look, drawn at a fixed width so every share looks the same.
struct ShareCardView: View {
    static let width: CGFloat = 360

    let card: ShareCard

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(card.title).font(Theme.font(22, weight: .bold)).foregroundStyle(Theme.text)
            if card.route.count >= 2 {
                RouteView(points: card.route, shares: card.routeShares).frame(height: 220)
            }
            if !card.numbers.isEmpty {
                HStack(alignment: .top, spacing: 0) {
                    ForEach(card.numbers.indices, id: \.self) { index in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(card.numbers[index].value).font(Theme.number(22)).foregroundStyle(Theme.text)
                            Text(card.numbers[index].label).font(Theme.font(12)).foregroundStyle(Theme.text2)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
            if !card.lines.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(card.lines.indices, id: \.self) { index in
                        HStack(alignment: .firstTextBaseline) {
                            Text(card.lines[index].label).font(Theme.font(15)).foregroundStyle(Theme.text)
                            Spacer(minLength: 12)
                            // The set keeps one line; a long exercise name wraps instead.
                            Text(card.lines[index].value).font(Theme.number(15, weight: .regular)).foregroundStyle(Theme.text)
                                .fixedSize(horizontal: true, vertical: false)
                        }
                    }
                }
            }
            HStack(alignment: .firstTextBaseline) {
                Text(card.foot).font(Theme.font(12.5)).foregroundStyle(Theme.text2)
                Spacer(minLength: 12)
                Text("FlowState").font(Theme.font(12.5, weight: .semibold)).foregroundStyle(Theme.accent)
            }
        }
        .padding(22)
        .frame(width: Self.width)
        .background(RoundedRectangle(cornerRadius: 22).fill(Theme.surface))
        .padding(14)
        .background(Theme.page)
        .environment(\.colorScheme, .dark)
        // One size at any text setting, so the picture looks the same wherever it goes.
        .dynamicTypeSize(.large)
    }
}

/// A toolbar share button: draws the card on the phone and hands the picture to the share sheet,
/// which sends it only where you pick.
struct ShareCardButton: View {
    let card: ShareCard

    var quiet = false
    @State private var showing = false

    var body: some View {
        Button { showing = true } label: { Image(systemName: "square.and.arrow.up") }
            .accessibilityLabel("Preview before sharing")
            .sheet(isPresented: $showing) {
                ShareOptions(source: card, details: !quiet)
            }
    }
}

private struct ShareOptions: View {
    let source: ShareCard
    @State var details: Bool
    @State private var map = false
    @Environment(\.dismiss) private var dismiss
    private var card: ShareCard { source.sharing(details: details, map: map) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    Toggle("Include workout numbers", isOn: $details)
                    if !source.route.isEmpty { Toggle("Include route", isOn: $map) }
                }.padding()
                ScrollView(.horizontal) { ShareCardView(card: card) }
                CardExport(card: card).id("\(details)-\(map)").padding()
            }.flowPage().navigationTitle("Share preview")
                .toolbar { Button("Cancel") { dismiss() } }
        }
    }
}

private struct CardExport: View {
    let card: ShareCard
    @State private var image: Image?

    var body: some View {
        Group {
            if let image {
                ShareLink(item: image, preview: SharePreview(card.title, image: image)) {
                    Label("Share image", systemImage: "square.and.arrow.up")
                }
                .accessibilityLabel("Share as an image")
            } else {
                // Drawn while the picture renders, so the task below has a view to run on.
                Image(systemName: "square.and.arrow.up").foregroundStyle(Theme.text2.opacity(0.4))
                    .accessibilityHidden(true)
            }
        }
        .task(id: card) { image = render() }
    }

    private func render() -> Image? {
        let renderer = ImageRenderer(content: ShareCardView(card: card))
        renderer.scale = 3
        return renderer.uiImage.map { Image(uiImage: $0) }
    }
}
