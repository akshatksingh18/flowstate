import SwiftUI

/// Under a tag's panel on the Tags page: what else was usually true on its nights, as its share of
/// the tag's nights against its share of the other nights, then the tag's nights without the main
/// one, compared once there are five.
struct TagCompanionPanel: View {
    let name: String
    let companions: TagCompanions
    let row: (TagEffect.Difference) -> AnyView

    var body: some View {
        Panel(TagWords.cameWith(name), trailing: "its nights · others", footer: TagWords.cameWithFoot) {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(companions.companions, id: \.name) { companion in companionRow(companion) }
                Rectangle().fill(Theme.edge).frame(height: 1)
                alone(companions.alone)
            }
        }
    }

    private func companionRow(_ companion: TagCompanions.Companion) -> some View {
        HStack(spacing: 12) {
            Text(TagName.shown(companion.name)).font(Theme.font(14.5)).frame(maxWidth: .infinity, alignment: .leading)
            VStack(spacing: 5) {
                meter(companion.tagShare, Theme.trends)
                meter(companion.otherShare, Theme.text2.opacity(0.6))
            }
            .frame(width: 96)
            VStack(alignment: .trailing, spacing: 1) {
                Text(TagWords.share(companion.withTag, of: companion.tagNights))
                Text(TagWords.share(companion.withOthers, of: companion.otherNights))
            }
            .font(Theme.font(12.5)).monospacedDigit().foregroundStyle(Theme.text2)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(TagWords.companionLabel(companion, tag: name))
    }

    private func meter(_ share: Double, _ color: Color) -> some View {
        GeometryReader { size in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.track)
                Capsule().fill(color).frame(width: size.size.width * min(max(share, 0), 1))
            }
        }
        .frame(height: 7)
    }

    @ViewBuilder
    private func alone(_ alone: TagCompanions.Alone) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(TagWords.alone(name, without: alone.without)).font(Theme.font(15, weight: .semibold))
            Spacer(minLength: 8)
            Text(TagWords.aloneCount(alone)).font(Theme.font(13.5)).monospacedDigit().foregroundStyle(Theme.text2)
        }
        if alone.isReady {
            if alone.differences.contains(where: \.isClear) {
                ForEach(alone.differences, id: \.metric) { difference in row(difference) }
            } else {
                Text(TagWords.unclear).font(Theme.font(14)).foregroundStyle(Theme.text2).fixedSize(horizontal: false, vertical: true)
            }
        } else {
            StepBar(have: min(alone.nights, TagEffect.minimumNights), need: TagEffect.minimumNights)
        }
        Text(TagWords.aloneSub(alone, tag: name)).font(Theme.font(12.5)).foregroundStyle(Theme.text2)
            .fixedSize(horizontal: false, vertical: true)
    }
}
