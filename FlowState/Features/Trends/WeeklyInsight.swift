import SwiftUI

struct WeeklyInsight: View {
    let model: TrendsModel
    let quiet: Bool
    let data: ScreenData
    let sync: HealthSync
    @State private var replay: Day?
    @AppStorage("weeklyInsightMetric") private var choice = TrendsModel.Metric.steps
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
                Poster(family: .trends, symbol: "chart.line.uptrend.xyaxis") {
                VStack(alignment: .leading, spacing: 14) {
                if choices.count > 1 {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack {
                            ForEach(choices, id: \.self) { item in
                                Button { choice = item } label: {
                                    Text(item.rawValue).font(Theme.font(15, weight: .semibold))
                                        .padding(.horizontal, 14).frame(minHeight: 44)
                                        .foregroundStyle(metric == item ? Theme.page : Theme.text)
                                        .background(Capsule().fill(metric == item ? Theme.trends : Theme.surfaceHigh))
                                        .contentShape(Capsule())
                                }
                                .buttonStyle(.plain)
                                .accessibilityAddTraits(metric == item ? .isSelected : [])
                            }
                        }
                    }
                } else { Text(metric.rawValue).font(.headline) }
                Text("Daily average · " + span(-7, -1)).font(.subheadline).foregroundStyle(Theme.text2)
                Text(summary.average).font(Theme.display(44))
                Text(TrendsModel.pairedChange(pairs, metric: metric, unit: model.units[metric] ?? ""))
                    .foregroundStyle(Theme.text2)
                bars(pairs, metric)
                SourceLink {
                    NumberSource(title: metric.rawValue, kind: metric.source.kind,
                                 explanation: metric.source.detail + " The average uses available days in the latest week. Change uses only weekdays with values in both weeks.",
                                 coverage: SourceCoverage(end: model.today.adding(days: -1), days: 14,
                                                          values: (model.series[metric] ?? []).map(\.day)))
                }
                Text("Tap a day to compare its timeline with the week before.").font(.footnote).foregroundStyle(Theme.text2)
                }
                }
                Panel(flush: true) {
                    Button { detail = true } label: {
                        Label("Compare weekdays", systemImage: "arrow.right")
                            .frame(maxWidth: .infinity, minHeight: 50, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                }
            }
            .navigationDestination(isPresented: Binding(get: { replay != nil }, set: { if !$0 { replay = nil } })) {
                if let replay { DayReplay(data: data, sync: sync, initial: replay, comparing: replay.adding(days: -7)) }
            }
            .sheet(isPresented: $detail) {
                NavigationStack {
                    ScrollView {
                        VStack(alignment: .leading) {
                            Text(span(-14, -8) + " → " + span(-7, -1) + (model.units[metric].map { $0.isEmpty ? "" : " · " + $0 } ?? ""))
                            if metric == .steps, let words = TrendsModel.explanation(pairs) {
                                Text(words).fixedSize(horizontal: false, vertical: true).padding(.vertical, 10)
                            }
                            ForEach(pairs, id: \.date) { pair in
                                let values = [pair.previous, pair.recent].map { value in
                                    value.map { TrendsModel.text(metric, $0) } ?? "—"
                                }
                                NavigationLink {
                                    DayReplay(data: data, sync: sync, initial: pair.date, comparing: pair.date.adding(days: -7))
                                } label: {
                                RowView(item: RowItem(Format.shortDate(pair.date.adding(days: -7)) + " → " + Format.shortDate(pair.date),
                                                      sub: values.joined(separator: " → "), value: change(pair, metric)))
                                    Image(systemName: "chevron.right")
                                }.buttonStyle(.plain)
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

    private func bars(_ pairs: [TrendsModel.Pair], _ metric: TrendsModel.Metric) -> some View {
        let high = max(1, (pairs.compactMap(\.previous) + pairs.compactMap(\.recent)).max() ?? 1)
        return VStack(spacing: 10) {
            HStack(alignment: .bottom) {
                ForEach(pairs, id: \.date) { pair in
                    Button { replay = pair.date } label: {
                        VStack {
                            HStack(alignment: .bottom, spacing: 3) {
                                bar(pair.previous, high).opacity(0.38)
                                bar(pair.recent, high)
                            }
                            Text(Format.weekday(pair.date)).font(.caption)
                        }.frame(maxWidth: .infinity).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Format.shortDate(pair.date) + ", change " + (pair.delta == nil ? "unavailable" : change(pair, metric)))
                    .accessibilityHint("Compare both days")
                }
            }
            Text("Previous week · \(pairs.compactMap(\.previous).count)/7     Last week · \(pairs.compactMap(\.recent).count)/7")
                .font(.caption).foregroundStyle(Theme.text2)
        }
    }

    @ViewBuilder private func bar(_ value: Double?, _ high: Double) -> some View {
        if let value {
            Capsule().fill(Theme.trends).frame(width: 10, height: max(2, CGFloat(value / high) * 96))
        } else { Text("–").font(.caption) }
    }
}
