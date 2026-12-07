import SwiftUI

/// Time in each heart-rate zone as one stacked bar in the zone colours, with the minutes of each zone that has any below.
struct ZoneStack: View {
    /// Seconds per zone, easiest first.
    let seconds: [Double]

    var body: some View {
        let total = max(1, seconds.reduce(0, +))
        let used = seconds.indices.filter { seconds[$0] > 0 }
        VStack(alignment: .leading, spacing: 8) {
            GeometryReader { geometry in
                let gaps = CGFloat(max(0, seconds.filter { $0 > 0 }.count - 1)) * 2
                HStack(spacing: 2) {
                    ForEach(seconds.indices, id: \.self) { index in
                        if seconds[index] > 0 {
                            Rectangle().fill(Theme.zones[min(index, Theme.zones.count - 1)])
                                .frame(width: (geometry.size.width - gaps) * seconds[index] / total)
                        }
                    }
                }
            }
            .frame(height: 10)
            .clipShape(Capsule())
            ChipRow(spacing: 10) {
                ForEach(used, id: \.self) { index in
                    HStack(spacing: 4) {
                        RoundedRectangle(cornerRadius: 2).fill(Theme.zones[min(index, Theme.zones.count - 1)]).frame(width: 9, height: 9)
                        Text("\(WorkoutDetailModel.zoneNames[min(index, WorkoutDetailModel.zoneNames.count - 1)]) \(WorkoutDetailModel.zoneTime(seconds[index]))")
                            .font(Theme.font(12)).foregroundStyle(Theme.text2)
                    }
                }
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(used.map { "\(WorkoutDetailModel.zoneNames[min($0, 4)]) \(WorkoutDetailModel.zoneTime(seconds[$0]))" }.joined(separator: ", "))
    }
}
