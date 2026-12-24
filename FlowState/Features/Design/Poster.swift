import SwiftUI

/// One colour family per kind of data, the same on every page: a bright colour for numbers, icons
/// and buttons on the dark page, and two deep ones for the posters.
enum Family: CaseIterable {
    case today, train, food, body, trends, sleep, heart, water

    /// Bright, posterFrom, posterTo.
    var hexes: (bright: UInt32, from: UInt32, to: UInt32) {
        switch self {
        case .today: (0x7FE08A, 0x1C7F46, 0x0F6266)
        case .train: (0xFF8A4F, 0xC43D12, 0xA3205A)
        case .food: (0xFFC83F, 0xA15C00, 0xB03A1C)
        case .body: (0x45CFE6, 0x0B7190, 0x2747A8)
        case .trends: (0xF584CB, 0xA52A86, 0x5F35B5)
        case .sleep: (0x9D98FF, 0x4B3FC4, 0x2C2A86)
        case .heart: (0xFF7D90, 0xB4234C, 0x7D1F6C)
        case .water: (0x5CB8FF, 0x1764B8, 0x143F96)
        }
    }

    var from: Color { Color(hex: hexes.from) }

    var gradient: LinearGradient {
        LinearGradient(colors: [Color(hex: hexes.from), Color(hex: hexes.to)], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    /// The poster behind a tone's score.
    static func of(_ tone: Tone) -> Family {
        switch tone {
        case .band, .recovery, .muted: .today
        case .strain: .train
        case .sleep: .sleep
        case .food: .food
        case .heart: .heart
        case .body: .body
        case .trends: .trends
        case .water: .water
        }
    }
}

/// A page's main card: a deep colour, white text and buttons, and its symbol large and faded in the
/// top corner.
struct Poster<Content: View>: View {
    let family: Family
    let symbol: String
    var padding: CGFloat = 18
    var symbolSize: CGFloat = 120
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) { content }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(padding)
            .posterInk()
            .background { PosterSurface(family: family, symbol: symbol, symbolSize: symbolSize) }
    }
}

struct PosterSurface: View {
    let family: Family
    let symbol: String
    var symbolSize: CGFloat = 120

    var body: some View {
        RoundedRectangle(cornerRadius: Theme.posterCorner, style: .continuous)
            .fill(family.gradient)
            .overlay(alignment: .topTrailing) {
                Image(systemName: symbol)
                    .font(.system(size: symbolSize, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.13))
                    .rotationEffect(.degrees(-14))
                    .offset(x: symbolSize * 0.16, y: -symbolSize * 0.12)
            }
            .clipShape(RoundedRectangle(cornerRadius: Theme.posterCorner, style: .continuous))
            .accessibilityHidden(true)
    }
}

extension View {
    /// Everything inside takes the poster's colours. The app itself is always dark, so the theme's
    /// colours keep their second set, the light one, for posters.
    func posterInk() -> some View {
        foregroundStyle(Theme.text)
            .tint(.white)
            .environment(\.colorScheme, .light)
    }

    /// Off a poster again: a system control drawn on one, or a sheet opened from one.
    func pageInk() -> some View {
        environment(\.colorScheme, .dark)
    }
}

/// A list row's symbol on a tint of its family's colour.
struct FamilyIcon: View {
    let symbol: String
    let color: Color

    var body: some View {
        Image(systemName: symbol).font(.system(size: 15, weight: .semibold)).foregroundStyle(color)
            .frame(width: 32, height: 32)
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(color.opacity(0.17)))
            .accessibilityHidden(true)
    }
}

extension DayFocus {
    var family: Family {
        switch self {
        case .meal, .food: .food
        case .bedtime: .sleep
        case .lift, .workouts, .resume: .train
        case .connect: .heart
        case .rest, .journal: .today
        }
    }

    var posterSymbol: String {
        switch self {
        case .meal, .food: "fork.knife"
        case .bedtime: "moon.stars.fill"
        case .lift, .workouts, .resume: "dumbbell.fill"
        case .connect: "heart.fill"
        case .rest: "bed.double.fill"
        case .journal: "book.fill"
        }
    }
}
