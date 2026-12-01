import SwiftUI

/// The stage timeline: one lane per stage, clock times below.
struct SleepTimelineView: View {
    let timeline: SleepTimeline
    let color: (String) -> Color

    private static let laneHeight: CGFloat = 26
    private static let labelWidth: CGFloat = 46
    private static let axisHeight: CGFloat = 18

    var body: some View {
        let lanes = SleepTimeline.lanes
        Canvas { context, size in
            let width = size.width - Self.labelWidth
            let x = { (position: Double) -> CGFloat in Self.labelWidth + width * CGFloat(position) }
            for (index, lane) in lanes.enumerated() {
                let top = CGFloat(index) * Self.laneHeight
                context.draw(Text(lane.name).font(.system(size: 11)).foregroundStyle(Theme.text2),
                             at: CGPoint(x: 0, y: top + Self.laneHeight / 2), anchor: .leading)
                context.fill(Path(CGRect(x: Self.labelWidth, y: top + Self.laneHeight - 0.5, width: width, height: 0.5)), with: .color(Theme.line))
            }
            for span in timeline.spans {
                let rect = CGRect(x: x(span.from), y: CGFloat(span.lane) * Self.laneHeight + 3,
                                  width: max(1, x(span.to) - x(span.from)), height: Self.laneHeight - 6)
                context.fill(Path(roundedRect: rect, cornerRadius: min(2, rect.width / 2)), with: .color(color(lanes[span.lane].name)))
            }
            for tick in timeline.ticks {
                let anchor: UnitPoint = tick.position <= 0 ? .bottomLeading : tick.position >= 1 ? .bottomTrailing : .bottom
                context.draw(Text(tick.label).font(Theme.fixedNumber(10, weight: .regular)).foregroundStyle(Theme.text2),
                             at: CGPoint(x: x(tick.position), y: size.height), anchor: anchor)
            }
        }
        .frame(height: CGFloat(lanes.count) * Self.laneHeight + Self.axisHeight)
        .accessibilityHidden(true)
    }
}
