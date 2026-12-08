import Charts
import SwiftUI

/// HRV on each tagged night against each other night, a dot a night with a tick at each median.
struct TagDots: View {
    let name: String
    /// ms
    let tagged: [Double]
    let others: [Double]

    /// The other nights' row; no tag may take this name.
    static let otherRow = TagName.reserved

    private struct Dot: Identifiable {
        let id: Int
        let group: String
        let value: Double
    }

    private var dots: [Dot] {
        others.enumerated().map { Dot(id: $0.offset, group: TagDots.otherRow, value: $0.element) }
            + tagged.enumerated().map { Dot(id: others.count + $0.offset, group: name, value: $0.element) }
    }

    var body: some View {
        Chart {
            ForEach(dots) { dot in
                PointMark(x: .value("HRV", dot.value), y: .value("Nights", dot.group))
                    .foregroundStyle(dot.group == TagDots.otherRow ? Theme.text2.opacity(0.55) : Theme.accent)
                    .symbolSize(dot.group == TagDots.otherRow ? 30 : 42)
            }
            ForEach([(TagDots.otherRow, Statistics.median(others)), (name, Statistics.median(tagged))], id: \.0) { group, median in
                if let median {
                    PointMark(x: .value("HRV", median), y: .value("Nights", group))
                        .symbol { Rectangle().fill(Theme.text).frame(width: 2, height: 22) }
                }
            }
        }
        .chartYScale(domain: [TagDots.otherRow, name])
        .chartXScale(domain: .automatic(includesZero: false))
        .chartXAxisLabel("HRV, ms")
        .frame(height: 110)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
    }

    private var label: String {
        let middle = { (values: [Double]) in Statistics.median(values).map { "\(Format.number($0)) ms" } ?? "no value" }
        return "HRV on each night: other nights around \(middle(others)), nights tagged \(name) around \(middle(tagged))"
    }
}
