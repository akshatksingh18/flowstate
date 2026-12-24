import SwiftUI

/// Coverage counts dates with a usable result, never the number of sensor samples.
struct SourceCoverage: Equatable {
    let dates: [Day]
    let available: [Day]
    let missing: [Day]

    init(end: Day, days: Int, values: [Day], calendar: Calendar = .current) {
        let window = (0..<max(0, days)).reversed().map { end.adding(days: -$0, calendar: calendar) }
        let present = Set(values)
        dates = window
        available = window.filter { present.contains($0) }
        missing = window.filter { !present.contains($0) }
    }
}

struct NumberSource: View {
    let title: String
    let kind: String
    let explanation: String
    let coverage: SourceCoverage
    var syncDate: Date?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text(kind).font(.headline).foregroundStyle(Theme.accent)
                    Text(title).font(Theme.display(32))
                    Text(explanation).fixedSize(horizontal: false, vertical: true)
                    if let first = coverage.dates.first, let last = coverage.dates.last {
                        Panel(first == last ? Format.shortDate(first) : Format.dateRange(first, last)) {
                            Text("\(coverage.available.count) of \(coverage.dates.count) \(coverage.dates.count == 1 ? "day" : "days") with a value").font(.headline)
                            Text(coverage.available.last.map { "Latest result · " + Format.shortDate($0) } ?? "No result in this period")
                                .foregroundStyle(Theme.text2)
                        }
                    }
                    if !coverage.missing.isEmpty {
                        DisclosureGroup("Missing days (\(coverage.missing.count))") {
                            Text(coverage.missing.map { Format.shortDate($0) }.joined(separator: ", "))
                                .font(.subheadline).padding(.vertical, 8).frame(maxWidth: .infinity, alignment: .leading)
                        }
                        Text("A missing value can mean an incomplete log, missing permissions or too little history. It doesn’t count as zero.")
                    }
                    if let syncDate {
                        Text("Last Health sync · " + Format.stamp(syncDate)).font(.footnote).foregroundStyle(Theme.text2)
                    }
                }.padding(Theme.gutter)
            }.flowPage().navigationTitle("Behind the number").navigationBarTitleDisplayMode(.inline)
                .toolbar { Button("Done") { dismiss() } }
        }
    }
}

struct SourceLink: View {
    let content: () -> NumberSource
    @State private var open = false

    var body: some View {
        Button("Where this comes from", systemImage: "info.circle") { open = true }
            .font(.subheadline).buttonStyle(TapArea()).sheet(isPresented: $open) { content() }
    }
}

extension TrendsModel.Metric {
    var source: (kind: String, detail: String) {
        switch self {
        case .recovery: ("Calculated", "Nightly Apple Health readings compared with your own baseline. Open Recovery for the available signals and their contributions.")
        case .sleepScore: ("Calculated", "Apple Health sleep intervals and your sleep target feed the score. Sleep details show how each part contributed.")
        case .strain: ("Calculated", "Waking heart rate from Apple Health contributes more at higher intensities. Gaps can leave a day incomplete.")
        case .hrv: ("Calculated", "Overnight heart rate variability from Apple Health, in milliseconds.")
        case .sleepingHeartRate: ("Calculated", "Heart rate readings during sleep from Apple Health.")
        case .breathing: ("Recorded", "Respiratory rate during sleep from Apple Health.")
        case .sleep: ("Calculated", "Time asleep from Apple Health, excluding time awake.")
        case .steps: ("Recorded", "Daily step totals from Apple Health.")
        case .weight: ("Calculated", "The seven-day average uses weigh-ins, so a trend value is not a new measurement.")
        case .calories, .protein: ("Calculated", "Food diary totals from logged portions and their nutrition values. A logged day can still be incomplete. Drafts are excluded.")
        }
    }
}

struct ScoreSource: View {
    let sync: HealthSync
    let data: ScreenData
    let day: Day
    let metric: TrendsModel.Metric

    var body: some View {
        SourceLink { details }
    }

    var details: NumberSource {
        let history = ScoreHistory(sync.history)
        let values = (0..<7).map { day.adding(days: -$0) }.filter { date in
            switch metric {
            case .recovery: Recovery.compute(date, history: history).value != nil
            case .sleepScore: SleepScore.compute(date, history: history, profile: sync.profile,
                                                target: data.preferences.sleepTarget).value != nil
            case .strain: Strain.compute(date, history: history, profile: sync.profile).value != nil
            default: false
            }
        }
        return NumberSource(title: metric.rawValue, kind: metric.source.kind,
                            explanation: metric.source.detail + " Coverage shows results for the selected date and six days before it.",
                            coverage: SourceCoverage(end: day, days: 7, values: values), syncDate: sync.lastSync)
    }
}
