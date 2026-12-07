import SwiftUI

/// Opens a finished month's review from the month calendar.
struct MonthReviewRoute: Hashable {
    let month: Day
}

/// A finished month added up: best night, hardest day, Recovery, running, lifting and weight.
struct MonthReviewView: View {
    let sync: HealthSync
    let data: ScreenData
    let month: Day

    @State private var review: MonthReview?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                if let review { content(review) } else { ProgressView().frame(maxWidth: .infinity).padding(.top, 80) }
            }
            .padding(.horizontal, Theme.gutter)
            .padding(.bottom, 24)
        }
        .tabPage()
        .navigationTitle(review?.title ?? "Month")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: sync.revision) { await load() }
    }

    @ViewBuilder
    private func content(_ review: MonthReview) -> some View {
        Panel {
            VStack(alignment: .leading, spacing: 4) {
                Text("Your \(review.title)").font(Theme.font(22, weight: .bold))
                Text(review.sub).font(Theme.font(14)).foregroundStyle(Theme.text2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        if review.lines.isEmpty {
            Text("Nothing was recorded this month.").font(Theme.font(14)).foregroundStyle(Theme.text2)
        } else {
            RowsPanel("In review", footer: "Scores as on their pages; distance from the Watch's runs; weight from the first and last week's weigh-ins.",
                      items: review.lines.map { RowItem($0.label, sub: $0.sub, value: $0.value, unit: $0.unit) })
        }
    }

    /// Scores over a month take time, so the review is made off the main thread; a month older than
    /// the stored half-year reads the longer history.
    private func load() async {
        let today = Day(.now)
        let back = Int((today.start().timeIntervalSince(month.start()) / 86_400).rounded())
        let inputs = back + 31 > ScoreHistory.span - 40 ? await sync.longHistory(back + ScoreHistory.span) : sync.history
        let lifts = data.lifts().finished
        let weights = data.weighIns()
        let preferences = data.preferences
        let massUnit = preferences.massUnit ?? weights.last?.enteredUnit ?? .kg
        let (month, profile, target, units) = (month, sync.profile, preferences.sleepTarget, preferences.units)
        let made = await Task.detached(priority: .userInitiated) {
            MonthReview.make(containing: month, history: inputs, lifts: lifts, weights: weights, profile: profile,
                             sleepTarget: target, units: units, massUnit: massUnit)
        }.value
        if !Task.isCancelled { review = made }
    }
}
