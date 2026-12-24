import SwiftUI

/// Opens the Tags page, from Trends or Recovery's card.
struct TagsRoute: Hashable {}

/// Tags: each tag's nights against your other nights over 90 days, what is clearly different with a
/// likely range, HRV's nights as dots, the day after's Strain and calories eaten, what usually came with
/// it, and the tags still collecting nights.
struct TagsView: View {
    let sync: HealthSync
    let data: ScreenData

    @State private var effects: [TagEffect]?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                if let effects {
                    if effects.isEmpty {
                        Panel { Text(TagWords.empty).font(Theme.font(14)).foregroundStyle(Theme.text2).fixedSize(horizontal: false, vertical: true) }
                    }
                    ForEach(effects, id: \.name) { effect in panel(effect) }
                    Text(TagWords.footer).font(Theme.font(12.5)).foregroundStyle(Theme.text2)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    ProgressView().frame(maxWidth: .infinity).padding(.top, 80)
                }
                if let error = data.error { Text(error).font(.caption).foregroundStyle(Theme.red) }
            }
            .padding(.horizontal, Theme.gutter)
            .padding(.bottom, 24)
        }
        .tabPage()
        .navigationTitle("Tags")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: DayLoad(day: Day(DemoMode.now), revision: sync.revision, writes: data.revision)) {
            let demo = DemoMode.page == "tags"
            if demo { DemoReady.shared.begin() }
            defer { if demo { DemoReady.shared.end() } }
            effects = await Self.effects(data: data, history: sync.history, profile: sync.profile, through: Day(DemoMode.now))
        }
    }

    /// The 90 days' effects, worked out off the main thread: Recovery for each night, Strain for each day after
    /// (with `profile`; Recovery's card leaves it out) and the reshuffles.
    static func effects(data: ScreenData, history inputs: [DailyInputs], profile: Profile? = nil, through day: Day) async -> [TagEffect] {
        let logs = data.tagLogs(endingOn: day, days: TagEffect.days)
        return await Task.detached(priority: .userInitiated) {
            TagEffect.make(TagEffect.nights(today: day, history: ScoreHistory(inputs), logs: logs, profile: profile))
        }.value
    }

    @ViewBuilder
    private func panel(_ effect: TagEffect) -> some View {
        if effect.isReady {
            Panel(TagName.shown(effect.name), trailing: TagWords.counts(effect)) {
                if effect.differences.contains(where: \.isClear) {
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(effect.differences, id: \.metric) { difference in row(difference) }
                    }
                } else {
                    Text(TagWords.unclear).font(Theme.font(14)).foregroundStyle(Theme.text2).fixedSize(horizontal: false, vertical: true)
                }
                if effect.differences.contains(where: { $0.metric == .hrv }) {
                    TagDots(name: TagName.shown(effect.name), tagged: effect.taggedHRV, others: effect.otherHRV).padding(.top, 14)
                }
            }
            if let companions = effect.companions {
                TagCompanionPanel(name: TagName.shown(effect.name), companions: companions) { AnyView(row($0)) }
            }
        } else {
            let progress = TagWords.progress(effect)
            Panel(TagName.shown(effect.name), trailing: progress.title) {
                StepBar(have: progress.have, need: TagEffect.minimumNights)
                Text(progress.sub).font(Theme.font(13.5)).foregroundStyle(Theme.text2).padding(.top, 8)
            }
        }
    }

    private func row(_ difference: TagEffect.Difference) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(TagWords.name(difference.metric)).font(Theme.font(15, weight: .semibold))
                Text(TagWords.sub(difference, units: data.preferences.units)).font(Theme.font(12.5)).foregroundStyle(Theme.text2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            Text(difference.isClear ? TagWords.change(difference, units: data.preferences.units) : "No clear difference")
                .font(Theme.font(difference.isClear ? 17 : 13.5, weight: .semibold)).monospacedDigit()
                .foregroundStyle(difference.isClear ? Theme.text : Theme.text2)
                .multilineTextAlignment(.trailing)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Nights so far toward the ones needed, a step each.
struct StepBar: View {
    let have: Int
    let need: Int

    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<need, id: \.self) { step in
                Capsule().fill(step < have ? Theme.trends : Theme.track).frame(height: 6)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(min(have, need)) of \(need) nights")
    }
}
