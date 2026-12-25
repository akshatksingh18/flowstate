import SwiftUI

/// The front and back of a body, each muscle filled by how close this week's sets are to its usual
/// week. The bars below it say the same in words, so the colour never stands alone.
struct MuscleFigure: View {
    let week: MuscleWeek

    var body: some View {
        HStack(spacing: 28) {
            side(MuscleShapes.front, "Front")
            side(MuscleShapes.back, "Back")
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(LiftText.figure(week))
        .listRowSeparator(.hidden, edges: .bottom)
    }

    private func side(_ shapes: [MuscleShapes.Part], _ title: String) -> some View {
        VStack(spacing: 6) {
            Canvas { context, size in
                let scale = size.height / MuscleShapes.size.height
                let half = MuscleShapes.outline
                let bodyColor = GraphicsContext.Shading.color(Theme.surfaceHigh)
                context.fill(MuscleShapes.head(scale), with: bodyColor)
                for mirrored in [false, true] {
                    context.fill(MuscleShapes.path(half, scale: scale, mirrored: mirrored), with: bodyColor)
                }
                for part in shapes {
                    let level = week.level(part.muscle)
                    let color = level > 0 ? Theme.train.opacity(0.3 + 0.7 * level) : Theme.text.opacity(0.14)
                    for mirrored in [false, true] {
                        context.fill(MuscleShapes.path(part.points, scale: scale, mirrored: mirrored), with: .color(color))
                    }
                }
            }
            .aspectRatio(MuscleShapes.size.width / MuscleShapes.size.height, contentMode: .fit)
            .frame(height: 210)
            Text(title).font(Theme.font(12)).foregroundStyle(Theme.text2)
        }
    }
}

/// The figure's own drawing: the left half as points on a 100 × 200 grid, joined by smooth curves
/// and mirrored for the right.
enum MuscleShapes {
    struct Part {
        let muscle: Muscle
        let points: [CGPoint]

        init(_ muscle: Muscle, _ points: [(CGFloat, CGFloat)]) {
            self.muscle = muscle
            self.points = points.map { CGPoint(x: $0.0, y: $0.1) }
        }
    }

    static let size = CGSize(width: 100, height: 200)

    static let outline: [CGPoint] = [
        (51, 22), (44, 23), (43, 31), (35, 35), (26, 38), (21, 45), (20, 56), (17, 70), (14, 82), (10, 98), (7, 107), (9, 113), (13, 111),
        (16, 101), (22, 86), (27, 72), (30, 60), (32, 72), (33, 84), (31, 95), (28, 108), (28, 124), (31, 144), (30, 158), (33, 176), (34, 188),
        (30, 195), (35, 198), (41, 195), (41, 184), (44, 164), (43, 148), (47, 128), (49, 110), (51, 106),
    ].map { CGPoint(x: $0.0, y: $0.1) }

    static let front: [Part] = [
        Part(.shoulders, [(35, 37), (27, 40), (23, 46), (22, 55), (26, 55), (30, 47)]),
        Part(.chest, [(49, 41), (38, 40), (32, 47), (32, 55), (39, 60), (49, 58)]),
        Part(.biceps, [(28, 56), (22, 58), (20, 68), (21, 76), (26, 71), (29, 62)]),
        Part(.abs, [(49, 62), (41, 63), (39, 74), (40, 88), (44, 99), (49, 103)]),
        Part(.quads, [(33, 104), (30, 114), (31, 130), (34, 143), (41, 143), (45, 128), (46, 113), (40, 107)]),
        Part(.calves, [(33, 154), (33, 166), (36, 180), (40, 170), (41, 156), (37, 152)]),
    ]

    static let back: [Part] = [
        Part(.back, [(49, 32), (44, 35), (37, 40), (33, 50), (33, 62), (36, 76), (42, 86), (49, 90)]),
        Part(.shoulders, [(35, 38), (27, 40), (23, 46), (22, 55), (26, 55), (31, 47)]),
        Part(.triceps, [(28, 57), (22, 58), (19, 68), (19, 77), (25, 73), (29, 63)]),
        Part(.glutes, [(49, 95), (39, 94), (32, 101), (31, 111), (39, 116), (49, 113)]),
        Part(.hamstrings, [(32, 117), (31, 130), (34, 145), (41, 145), (45, 130), (47, 118), (39, 120)]),
        Part(.calves, [(33, 151), (32, 162), (36, 176), (40, 174), (42, 162), (41, 151), (37, 149)]),
    ]

    static func head(_ scale: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: 41 * scale, y: 2 * scale, width: 18 * scale, height: 24 * scale))
    }

    /// A closed Catmull-Rom curve through the points.
    static func path(_ points: [CGPoint], scale: CGFloat, mirrored: Bool) -> Path {
        let placed = points.map { CGPoint(x: (mirrored ? size.width - $0.x : $0.x) * scale, y: $0.y * scale) }
        let count = placed.count
        return Path { path in
            guard count > 2 else { return }
            path.move(to: placed[0])
            for index in 0..<count {
                let before = placed[(index + count - 1) % count], from = placed[index]
                let to = placed[(index + 1) % count], after = placed[(index + 2) % count]
                path.addCurve(to: to,
                              control1: CGPoint(x: from.x + (to.x - before.x) / 6, y: from.y + (to.y - before.y) / 6),
                              control2: CGPoint(x: to.x - (after.x - from.x) / 6, y: to.y - (after.y - from.y) / 6))
            }
            path.closeSubpath()
        }
    }
}
