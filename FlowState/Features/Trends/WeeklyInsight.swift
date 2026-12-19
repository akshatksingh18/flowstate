import SwiftUI

struct WeeklyInsight: View {
    let model: TrendsModel
    let quiet: Bool
    @State private var choice = TrendsModel.Metric.steps
    @State private var detail = false

    private var choices: [TrendsModel.Metric] {
        let list: [TrendsModel.Metric] = quiet ? [.steps, .sleep, .protein, .hrv] : [.steps, .sleep, .strain, .protein, .recovery, .weight]
        return list.filter { model.comparison($0) != nil }
    }

    var body: some View {
        let metric = choices.contains(choice) ? choice : choices.first ?? .steps
        let pairs = model.pairs(metric)
        if let summary = model.comparison(metric) {
            VStack(alignment: .leading, spacing: 14) {
                if choices.count > 1 {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack {
                            ForEach(choices, id: \.self) { item in
                                Button(item.rawValue) { choice = item }
                                    .buttonStyle(.bordered).tint(metric == item ? Theme.accent : Theme.text2)
                            }
                        }
                    }
                } else { Text(metric.rawValue).font(.headline) }
                Text(span(-7, -1)).font(.subheadline).foregroundStyle(Theme.text2)
                Text(summary.average).font(Theme.display(44))
                Text((summary.change ?? "Too few days to compare") + " · vs " + span(-14, -8))
                    .foregroundStyle(Theme.text2)
                bars(pairs)
                Panel {
                    if metric == .steps, let words = TrendsModel.explanation(pairs) {
                        Text(words).fixedSize(horizontal: false, vertical: true)
                    }
                    Button("See daily differences", systemImage: "arrow.right") { detail = true }
                        .padding(.top, 8)
                }
            }
            .sheet(isPresented: $detail) {
                NavigationStack {
                    ScrollView {
                        VStack(alignment: .leading) {
                            Text(span(-14, -8) + " → " + span(-7, -1))
                            Text(model.units[metric] ?? "").foregroundStyle(Theme.text2)
                            ForEach(pairs, id: \.date) { pair in
                                let values = [pair.previous, pair.recent].map { value in
                                    value.map { TrendsModel.text(metric, $0) } ?? "—"
                                }
                                RowView(item: RowItem(Format.shortDate(pair.date.adding(days: -7)) + " → " + Format.shortDate(pair.date),
                                                      sub: values.joined(separator: " → "), value: change(pair, metric)))
                                Divider()
                            }
                            Text("A dash means no reading. Today is still in progress.").font(.caption)
                        }.padding()
                    }.flowPage().navigationTitle(metric.rawValue)
                        .toolbar { Button("Done") { detail = false } }
                }
            }
        } else {
            Text("Your first complete days will appear here. A comparison needs four readings in each week.")
                .foregroundStyle(Theme.text2)
        }
    }

    private func span(_ start: Int, _ end: Int) -> String {
        Format.shortDate(model.today.adding(days: start)) + " – " + Format.shortDate(model.today.adding(days: end))
    }

    private func change(_ pair: TrendsModel.Pair, _ metric: TrendsModel.Metric) -> String {
        guard let delta = pair.delta else { return "—" }
        return metric == .sleep ? Format.signedDuration(delta * 3600)
            : Format.signed(delta, digits: metric == .weight || metric == .strain ? 1 : 0)
    }

    private func bars(_ pairs: [TrendsModel.Pair]) -> some View {
        let high = max(1, (pairs.compactMap(\.previous) + pairs.compactMap(\.recent)).max() ?? 1)
        return VStack(spacing: 10) {
            HStack(alignment: .bottom) {
                ForEach(pairs, id: \.date) { pair in
                    VStack {
                        HStack(alignment: .bottom, spacing: 3) {
                            bar(pair.previous, high).opacity(0.38)
                            bar(pair.recent, high)
                        }
                        Text(Format.weekday(pair.date)).font(.caption)
                    }.frame(maxWidth: .infinity)
                }
            }.accessibilityHidden(true)
            Text("Previous week · \(pairs.compactMap(\.previous).count)/7     Last week · \(pairs.compactMap(\.recent).count)/7")
                .font(.caption).foregroundStyle(Theme.text2)
        }
    }

    @ViewBuilder private func bar(_ value: Double?, _ high: Double) -> some View {
        if let value {
            Capsule().fill(Theme.accent).frame(width: 10, height: max(2, CGFloat(value / high) * 96))
        } else { Text("–").font(.caption) }
    }
}
