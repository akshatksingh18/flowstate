import Charts
import SwiftUI

/// The route as a line on the panel, shaded by pace from green (your fast end) through yellow to
/// orange (your slow end), with the start in green and the finish in white. No map: map tiles
/// would be a network request.
struct RouteView: View {
    let points: [RoutePoint]
    /// Each segment's pace, 0 fast to 1 slow; one colour when empty.
    var shares: [Double] = []

    var body: some View {
        Canvas { context, size in
            let latitudes = points.map(\.latitude), longitudes = points.map(\.longitude)
            guard let south = latitudes.min(), let north = latitudes.max(),
                  let west = longitudes.min(), let east = longitudes.max() else { return }
            // Longitude degrees shrink with latitude; scale both axes alike so the shape is true.
            let squeeze = cos((south + north) / 2 * .pi / 180)
            let width = max(1e-9, (east - west) * squeeze), height = max(1e-9, north - south)
            let scale = min((size.width - 20) / width, (size.height - 20) / height)
            let offsetX = (size.width - width * scale) / 2, offsetY = (size.height - height * scale) / 2
            let mapped = points.map {
                CGPoint(x: offsetX + ($0.longitude - west) * squeeze * scale, y: offsetY + (north - $0.latitude) * scale)
            }
            let style = StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round)
            if shares.count == mapped.count - 1 {
                for index in shares.indices {
                    var segment = Path()
                    segment.move(to: mapped[index])
                    segment.addLine(to: mapped[index + 1])
                    context.stroke(segment, with: .color(Self.color(shares[index])), style: style)
                }
            } else {
                var path = Path()
                path.addLines(mapped)
                context.stroke(path, with: .color(Theme.strain), style: style)
            }
            for (point, color) in [(mapped.last, Theme.text), (mapped.first, Theme.green)] {
                guard let point else { continue }
                let dot = Path(ellipseIn: CGRect(x: point.x - 6, y: point.y - 6, width: 12, height: 12))
                context.fill(dot, with: .color(color))
                context.stroke(dot, with: .color(Theme.surface), lineWidth: 2)
            }
        }
        .background(RoundedRectangle(cornerRadius: 10).fill(Theme.text.opacity(0.06)))
        .accessibilityLabel("Route")
    }

    /// Green, yellow, orange along 0–1.
    static func color(_ share: Double) -> Color {
        let stops: [(Double, Double, Double)] = [(0x2E, 0xE5, 0x9D), (0xE8, 0xC2, 0x4A), (0xFF, 0x8C, 0x42)]
        let position = min(1, max(0, share)) * 2
        let index = min(1, Int(position))
        let t = position - Double(index)
        let a = stops[index], b = stops[index + 1]
        return Color(red: (a.0 + (b.0 - a.0) * t) / 255, green: (a.1 + (b.1 - a.1) * t) / 255, blue: (a.2 + (b.2 - a.2) * t) / 255)
    }
}

/// The key under a coloured route.
struct RouteKey: View {
    var body: some View {
        HStack(spacing: 8) {
            Text("faster")
            Capsule()
                .fill(LinearGradient(colors: [RouteView.color(0), RouteView.color(0.5), RouteView.color(1)], startPoint: .leading, endPoint: .trailing))
                .frame(width: 110, height: 6)
            Text("slower")
        }
        .font(Theme.font(11.5))
        .foregroundStyle(Theme.text2)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Route colour: green faster, orange slower")
    }
}

/// Heart rate and pace along the workout over the shaded climb, each on its own scale so both
/// fill the chart; a finger reads both at one point.
struct OverTheRunChart: View {
    let trace: [RunTrace.Point]
    let units: Units

    @State private var chosen: Double?

    private struct Scale {
        let low: Double
        let high: Double

        init?(_ values: [Double], pad: Double) {
            guard let low = values.min(), let high = values.max() else { return nil }
            self.low = low - pad
            self.high = max(high + pad, low - pad + 1)
        }

        /// 0.12 at the low end, 0.95 at the high.
        func y(_ value: Double) -> Double { 0.12 + 0.83 * (value - low) / (high - low) }
    }

    var body: some View {
        let paces = trace.compactMap(\.pace), rates = trace.compactMap(\.heartRate), heights = trace.compactMap(\.altitude)
        let pace = Scale(paces.map { -$0 }, pad: 10), heart = Scale(rates, pad: 4)
        let lowest = heights.min() ?? 0, rise = max(1, (heights.max() ?? 0) - lowest)
        let picked = chosen.flatMap { distance in
            ChartReading.nearest(trace, to: distance) { $0.metres / units.distance.metres }
        }.map { trace[$0] }
        VStack(alignment: .leading, spacing: 10) {
            key(paces: paces, rates: rates, climb: heights.isEmpty ? nil : rise)
            Chart {
                ForEach(trace.indices, id: \.self) { index in
                    let point = trace[index]
                    let x = point.metres / units.distance.metres
                    if let altitude = point.altitude {
                        AreaMark(x: .value("Distance", x), yStart: .value("Floor", 0), yEnd: .value("Climb", 0.04 + 0.3 * (altitude - lowest) / rise),
                                 series: .value("Line", "Climb"))
                            .foregroundStyle(Theme.text.opacity(0.09))
                    }
                    if let value = point.pace, let pace {
                        LineMark(x: .value("Distance", x), y: .value("Pace", pace.y(-value)), series: .value("Line", "Pace"))
                            .interpolationMethod(.monotone)
                            .lineStyle(StrokeStyle(lineWidth: 2))
                            .foregroundStyle(Theme.strain)
                    }
                    if let value = point.heartRate, let heart {
                        LineMark(x: .value("Distance", x), y: .value("Heart rate", heart.y(value)), series: .value("Line", "Heart rate"))
                            .interpolationMethod(.monotone)
                            .lineStyle(StrokeStyle(lineWidth: 2))
                            .foregroundStyle(Theme.heart)
                    }
                }
                if let picked {
                    readingRule(x: picked.metres / units.distance.metres, ChartBubble(
                        value: picked.pace.map { paceText($0) } ?? "—",
                        unit: "/\(units.distanceName)",
                        when: [picked.heartRate.map { "\(Format.number($0)) bpm" }, "\(Format.number(picked.metres / units.distance.metres, digits: 1)) \(units.distanceName)"]
                            .compactMap { $0 }.joined(separator: " · ")))
                }
            }
            .chartXSelection(value: $chosen)
            .sensoryFeedback(.selection, trigger: picked?.metres)
            .chartYScale(domain: 0...1)
            .chartYAxis(.hidden)
            .chartXAxis {
                AxisMarks(values: .stride(by: 1)) { value in
                    AxisGridLine().foregroundStyle(Theme.line)
                    AxisValueLabel {
                        if let distance = value.as(Double.self) {
                            Text(Format.number(distance)).font(.system(size: 11)).foregroundStyle(Theme.text2)
                        }
                    }
                }
            }
            .frame(height: 150)
            .dynamicTypeSize(...TextSize.largestInCharts)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(spoken(paces: paces, rates: rates))
        }
    }

    /// The colours, each with its range: "Heart rate 118–166", "Pace 5:02–6:15 /km", "Climb 26 m".
    private func key(paces: [Double], rates: [Double], climb: Double?) -> some View {
        var items: [(text: String, color: Color, height: CGFloat)] = []
        if let low = rates.min(), let high = rates.max() { items.append(("Heart rate \(Format.number(low))–\(Format.number(high)) bpm", Theme.heart, 2)) }
        if let fast = paces.min(), let slow = paces.max() { items.append(("Pace \(paceText(fast))–\(paceText(slow)) /\(units.distanceName)", Theme.strain, 2)) }
        if let climb { items.append(("Height \(Format.number(climb)) m", Theme.text.opacity(0.25), 8)) }
        return ChipRow(spacing: 12) {
            ForEach(items.indices, id: \.self) { index in
                HStack(spacing: 5) {
                    RoundedRectangle(cornerRadius: 1.5).fill(items[index].color).frame(width: 12, height: items[index].height)
                    Text(items[index].text).font(Theme.font(11.5)).foregroundStyle(Theme.text2)
                }
            }
        }
        .accessibilityHidden(true)
    }

    /// Seconds per km as minutes and seconds per the chosen unit.
    private func paceText(_ secondsPerKilometre: Double) -> String {
        let seconds = Int((secondsPerKilometre * units.distance.metres / 1_000).rounded())
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    }

    private func spoken(paces: [Double], rates: [Double]) -> String {
        var parts: [String] = []
        if let low = rates.min(), let high = rates.max() { parts.append("heart rate \(Format.number(low)) to \(Format.number(high)) bpm") }
        if let fast = paces.min(), let slow = paces.max() { parts.append("pace \(paceText(fast)) to \(paceText(slow)) per \(units.distanceName)") }
        return "Over the run: " + parts.joined(separator: ", ")
    }
}

/// Apple's effort rating as ten steps, the rated ones filled.
struct EffortSteps: View {
    let value: Double

    var body: some View {
        HStack(spacing: 3) {
            ForEach(1...10, id: \.self) { step in
                RoundedRectangle(cornerRadius: 2)
                    .fill(Double(step) <= value.rounded() ? Theme.zones[3] : Theme.track)
                    .frame(width: 7, height: 10)
            }
        }
        .accessibilityHidden(true)
    }
}

/// A workout's heart rate over time, the line in each zone's colour; a finger reads any moment.
struct WorkoutHeartChart: View {
    let runs: [WorkoutDetailModel.HeartRun]

    @State private var chosen: Date?

    var body: some View {
        let points = runs.flatMap(\.points)
        let low = ((points.map(\.bpm).min() ?? 80) - 5).rounded(.down), high = ((points.map(\.bpm).max() ?? 180) + 5).rounded(.up)
        let picked = chosen.flatMap { time in
            ChartReading.nearest(points, to: time.timeIntervalSinceReferenceDate) { $0.time.timeIntervalSinceReferenceDate }
        }.map { points[$0] }
        Chart {
            ForEach(runs.indices, id: \.self) { index in
                ForEach(runs[index].points, id: \.time) { point in
                    LineMark(x: .value("Time", point.time), y: .value("Heart rate", point.bpm), series: .value("Run", index))
                        .lineStyle(StrokeStyle(lineWidth: 2.4, lineCap: .round))
                        .foregroundStyle(Theme.zones[min(runs[index].zone, Theme.zones.count - 1)])
                }
            }
            if let picked {
                readingRule(x: picked.time, ChartBubble(value: Format.number(picked.bpm), unit: "bpm", when: Format.clock(picked.time)))
            }
        }
        .chartXSelection(value: $chosen)
        .sensoryFeedback(.selection, trigger: picked?.time)
        .chartYScale(domain: low...high)
        .chartYAxis {
            AxisMarks(position: .leading, values: .automatic(desiredCount: 3)) { value in
                AxisGridLine().foregroundStyle(Theme.line)
                AxisValueLabel {
                    if let bpm = value.as(Double.self) { Text(Format.number(bpm)).font(.system(size: 11)).foregroundStyle(Theme.text2) }
                }
            }
        }
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 4)) { value in
                AxisGridLine().foregroundStyle(Theme.line)
                AxisValueLabel {
                    if let time = value.as(Date.self) { Text(Format.clock(time)).font(.system(size: 11)).foregroundStyle(Theme.text2) }
                }
            }
        }
        .frame(height: 140)
        .dynamicTypeSize(...TextSize.largestInCharts)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Heart rate over the workout, \(Format.number(points.map(\.bpm).min() ?? 0)) to \(Format.number(points.map(\.bpm).max() ?? 0)) beats a minute")
    }
}
