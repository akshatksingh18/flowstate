import SwiftUI

/// The calorie line: a bar of what was eaten up to the goal at its end (a mark at the goal when over
/// it), then the amount eaten.
struct FuelLineView: View {
    let line: FuelLine

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            GeometryReader { box in
                let width = box.size.width
                let filled = width * min(1, line.eaten / line.scale)
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.track)
                    if filled > 0 { Capsule().fill(line.isOver ? Theme.yellow : Theme.food).frame(width: max(8, filled)) }
                    if line.isOver, let goal = line.goal {
                        Rectangle().fill(Theme.text).frame(width: 2, height: 16)
                            .offset(x: min(width - 2, max(0, width * goal / line.scale - 1)))
                    }
                }
            }
            .frame(height: 10)
            .padding(.vertical, 3)
            Text(line.eatenText).font(Theme.font(13.5, weight: .semibold))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(line.eatenText)
    }
}
