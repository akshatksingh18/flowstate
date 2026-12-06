import SwiftUI

/// A score ring: a track, the filled share and the value in the middle. It fills and its number
/// counts up when it first shows, and both move to a new day's value, unless Reduce Motion is on.
struct ScoreRing: View {
    let fraction: Double
    let color: Color
    let size: CGFloat
    let text: String
    var sub: String?
    /// What the ring measures, for VoiceOver where no label beside it says so.
    var name: String?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isFilled = false

    var body: some View {
        let stroke = max(5, size * 0.09)
        let share = min(1, max(0, fraction.isFinite ? fraction : 0))
        ZStack {
            Circle().inset(by: stroke / 2 + 1).stroke(Theme.track, lineWidth: stroke)
            Circle().inset(by: stroke / 2 + 1)
                .trim(from: 0, to: isFilled || reduceMotion ? share : 0)
                .stroke(color, style: StrokeStyle(lineWidth: stroke, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(reduceMotion ? nil : .easeOut(duration: 0.5), value: isFilled)
                .animation(reduceMotion ? nil : .easeOut(duration: 0.5), value: share)
            VStack(spacing: 0) {
                MotionNumber(text: text).font(Theme.fixedNumber(size * 0.27, weight: .bold)).lineLimit(1).minimumScaleFactor(0.5)
                if let sub, !sub.isEmpty {
                    Text(sub).font(.system(size: max(11, size * 0.1))).foregroundStyle(Theme.text2).lineLimit(1).minimumScaleFactor(0.8)
                }
            }
            .padding(stroke * 1.4)
        }
        .frame(width: size, height: size)
        .onAppear { isFilled = true }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([name, text, sub].compactMap { $0 }.joined(separator: " "))
    }
}

/// A thin horizontal meter, 0–1.
struct MeterBar: View {
    let fraction: Double
    let color: Color
    var width: CGFloat = 70
    var height: CGFloat = 6

    var body: some View {
        let share = min(1, max(0, fraction.isFinite ? fraction : 0))
        ZStack(alignment: .leading) {
            Capsule().fill(Theme.track)
            Capsule().fill(color).frame(width: width * share)
        }
        .frame(width: width, height: height)
        .accessibilityHidden(true)
    }
}

/// A small line of recent values, the last one marked. The row beside it says the value.
struct Sparkline: View {
    let values: [Double]
    let color: Color
    var width: CGFloat = 84
    var height: CGFloat = 26

    var body: some View {
        Canvas { context, size in
            guard values.count >= 2, let low = values.min(), let high = values.max() else { return }
            let range = high - low > 0 ? high - low : 1
            let points = values.enumerated().map { index, value in
                CGPoint(
                    x: 2 + CGFloat(index) / CGFloat(values.count - 1) * (size.width - 4),
                    y: size.height - 3 - CGFloat((value - low) / range) * (size.height - 6)
                )
            }
            var path = Path()
            path.addLines(points)
            context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: 1.7, lineCap: .round, lineJoin: .round))
            if let last = points.last {
                context.fill(Path(ellipseIn: CGRect(x: last.x - 2.5, y: last.y - 2.5, width: 5, height: 5)), with: .color(color))
            }
        }
        .frame(width: width, height: height)
        .accessibilityHidden(true)
    }
}

/// A bar either side of a centre line: a contribution's share of the night's difference.
struct ShareBar: View {
    let share: Double
    let color: Color
    /// The share that fills one side.
    var full = 0.5
    var width: CGFloat = 120

    var body: some View {
        let half = width / 2
        // Too small to show reads as no bar.
        let length = min(half, abs(share) / full * half)
        ZStack(alignment: .leading) {
            Rectangle().fill(Theme.line).frame(width: 1, height: 14).offset(x: half)
            RoundedRectangle(cornerRadius: 2).fill(color)
                .frame(width: length < 0.5 ? 0 : max(1.5, length), height: 8)
                .offset(x: share >= 0 ? half : half - length)
        }
        .frame(width: width, height: 14, alignment: .leading)
        .accessibilityHidden(true)
    }
}

/// Your range as a soft band with the value as a dot, yellow outside it; the row says the numbers.
struct RangeBar: View {
    let mark: RangeMark
    var width: CGFloat = 64

    var body: some View {
        // The range takes the middle half, so a value well outside still shows.
        let span = max(mark.high - mark.low, .ulpOfOne)
        let low = mark.low - span / 2, high = mark.high + span / 2
        func x(_ value: Double) -> CGFloat { width * CGFloat(min(1, max(0, (value - low) / (high - low)))) }
        return ZStack(alignment: .leading) {
            Capsule().fill(Theme.track).frame(width: width, height: 6)
            Capsule().fill(Theme.text.opacity(0.22)).frame(width: x(mark.high) - x(mark.low), height: 6).offset(x: x(mark.low))
            Circle().fill(mark.isOut ? Theme.yellow : Theme.text).frame(width: 9, height: 9).offset(x: x(mark.value) - 4.5)
        }
        .frame(width: width, height: 10, alignment: .leading)
        .accessibilityHidden(true)
    }
}
