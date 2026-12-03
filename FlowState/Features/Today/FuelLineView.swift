import SwiftUI

/// The calorie line: a bar of what was eaten, with labelled ticks.
struct FuelLineView: View {
    let line: FuelLine

    var body: some View {
        Canvas { context, size in
            let bar = CGRect(x: 0, y: 24, width: size.width, height: 12)
            let x = { (value: Double) -> CGFloat in bar.width * CGFloat(min(1, max(0, value / line.scale))) }
            context.fill(Path(roundedRect: bar, cornerRadius: 6), with: .color(Theme.track))
            let filled = CGRect(x: 0, y: bar.minY, width: x(line.eaten), height: bar.height)
            if filled.width > 0 {
                context.fill(Path(roundedRect: filled, cornerRadius: min(6, filled.width / 2)), with: .color(Theme.food))
            }
            for mark in line.above + line.below {
                let tick = CGRect(x: min(size.width - 2, max(0, x(mark.value) - 1)), y: bar.minY - 6, width: 2, height: bar.height + 12)
                context.fill(Path(tick), with: .color(Self.color(mark.kind)))
            }

            func draw(_ marks: [FuelLine.Mark], y: CGFloat) {
                let texts = marks.map { mark in
                    context.resolve(Text(mark.label).font(Theme.fixedNumber(11, weight: .regular)).foregroundStyle(Self.color(mark.kind)))
                }
                let widths = texts.map { Double($0.measure(in: size).width) }
                let edges = FuelLine.positions(marks.map { Double(x($0.value)) }, widths: widths, total: Double(size.width))
                for (text, edge) in zip(texts, edges) { context.draw(text, at: CGPoint(x: edge, y: Double(y)), anchor: .topLeading) }
            }
            draw(line.above, y: 0)
            for (index, mark) in line.below.enumerated() { draw([mark], y: 46 + CGFloat(index) * 16) }
        }
        .frame(height: 44 + CGFloat(line.below.count) * 16)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel((line.above + line.below).map { "\($0.label) \(line.unit)" }.joined(separator: ", "))
    }

    private static func color(_ kind: FuelLine.Kind) -> Color {
        switch kind {
        case .eaten: Theme.food
        case .goal: Theme.text
        case .estimate, .projection, .apple: Theme.text2
        }
    }
}
