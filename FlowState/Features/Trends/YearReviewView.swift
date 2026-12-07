import SwiftUI

/// Opens a year's review from Trends.
struct YearReviewRoute: Hashable {
    let year: Int
}

/// A year added up: Recovery month by month, then the best month, running, lifting, sleep and weight.
struct YearReviewView: View {
    let sync: HealthSync
    let data: ScreenData
    let year: Int

    @State private var review: YearReview?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                if let review { content(review) } else { ProgressView().frame(maxWidth: .infinity).padding(.top, 80) }
            }
            .padding(.horizontal, Theme.gutter)
            .padding(.bottom, 24)
        }
        .tabPage()
        .navigationTitle(String(year))
        .navigationBarTitleDisplayMode(.inline)
        .task(id: sync.revision) { await load() }
    }

    @ViewBuilder
    private func content(_ review: YearReview) -> some View {
        Panel {
            VStack(alignment: .leading, spacing: 4) {
                Text("Your \(review.title)").font(Theme.font(22, weight: .bold))
                Text(review.sub).font(Theme.font(14)).foregroundStyle(Theme.text2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        if review.months.contains(where: { $0.recovery != nil }) {
            Panel("Recovery by month", footer: "Each month's average; a month with fewer than \(YearReview.minimumDays) scored days is left out.") {
                DailyBarChart(bars: review.months.map {
                    DailyBarChart.Bar(id: $0.name, label: $0.label, value: $0.recovery ?? 0, color: Theme.color(.recovery), when: $0.name)
                }, maximum: 100)
            }
        }
        if review.lines.isEmpty {
            Text("Nothing was recorded this year.").font(Theme.font(14)).foregroundStyle(Theme.text2)
        } else {
            RowsPanel("In review", footer: "Scores as on their pages; distance from the Watch's runs; weight from the first and last week's weigh-ins.",
                      items: review.lines.map { RowItem($0.label, sub: $0.sub, value: $0.value, unit: $0.unit) })
        }
    }

    /// A year of scores takes time, so the review is made off the main thread from the longer history.
    private func load() async {
        let today = Day(.now)
        let first = Day(year: year, month: 1, day: 1)
        let back = Int((today.start().timeIntervalSince(first.start()) / 86_400).rounded())
        let inputs = await sync.longHistory(back + ScoreHistory.span)
        let lifts = data.lifts().finished
        let weights = data.weighIns()
        let preferences = data.preferences
        let massUnit = preferences.massUnit ?? weights.last?.enteredUnit ?? .kg
        let (year, profile, units) = (year, sync.profile, preferences.units)
        let made = await Task.detached(priority: .userInitiated) {
            YearReview.make(year: year, today: today, history: inputs, lifts: lifts, weights: weights, profile: profile,
                            units: units, massUnit: massUnit)
        }.value
        if !Task.isCancelled { review = made }
    }
}
