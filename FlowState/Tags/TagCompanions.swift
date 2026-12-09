import Foundation

/// What else was usually true on a tag's nights (another tag, or a Friday or Saturday evening),
/// against the other nights, and the tag's nights without the main one, compared on their own once
/// there are enough. A companion shows when it was on at least half of the tag's nights and at least
/// 20 points more often than on the other nights: FlowState's own lines, not from a study. Pure.
struct TagCompanions: Equatable {
    /// A night whose evening was a Friday or Saturday.
    static let weekend = "Friday or Saturday"
    static let leastShare = 0.5
    static let leastGap = 0.2

    struct Companion: Equatable {
        let name: String
        /// The tag's nights with it, out of the tag's nights that can say (a food tag needs food logged).
        let withTag: Int
        let tagNights: Int
        /// The other nights with it, out of the other nights that can say.
        let withOthers: Int
        let otherNights: Int

        var tagShare: Double { tagNights > 0 ? Double(withTag) / Double(tagNights) : 0 }
        var otherShare: Double { otherNights > 0 ? Double(withOthers) / Double(otherNights) : 0 }
    }

    /// The tag's nights without its main companion, against the nights without the tag.
    struct Alone: Equatable {
        let without: String
        let nights: Int
        let others: Int
        /// Empty until both groups have `TagEffect.minimumNights`.
        let differences: [TagEffect.Difference]

        var isReady: Bool { nights >= TagEffect.minimumNights && others >= TagEffect.minimumNights }
    }

    /// Most uneven first.
    let companions: [Companion]
    let alone: Alone

    /// Nil when nothing came with the tag.
    static func make(_ name: String, _ nights: [TagEffect.Night]) -> TagCompanions? {
        let counted = nights.filter { !$0.skips.contains(name) && !$0.values.isEmpty }
        let tagged = counted.filter { $0.tags.contains(name) }
        let others = counted.filter { !$0.tags.contains(name) }
        let names = Set(counted.flatMap(\.tags)).subtracting([name]).sorted() + [weekend]
        let companions = names.compactMap { other -> Companion? in
            let tagSide = tagged.filter { !$0.skips.contains(other) }
            let otherSide = others.filter { !$0.skips.contains(other) }
            let companion = Companion(name: other, withTag: tagSide.filter { has(other, $0) }.count, tagNights: tagSide.count,
                                      withOthers: otherSide.filter { has(other, $0) }.count, otherNights: otherSide.count)
            guard companion.tagNights > 0, companion.tagShare >= leastShare, companion.tagShare - companion.otherShare >= leastGap
            else { return nil }
            return companion
        }.sorted { a, b in
            let gapA = a.tagShare - a.otherShare, gapB = b.tagShare - b.otherShare
            return gapA != gapB ? gapA > gapB : a.name < b.name
        }
        guard let main = companions.first else { return nil }
        let alone = tagged.filter { !$0.skips.contains(main.name) && !has(main.name, $0) }
        let ready = alone.count >= TagEffect.minimumNights && others.count >= TagEffect.minimumNights
        let differences = ready ? TagEffect.Metric.allCases.compactMap { metric in
            TagEffect.difference(metric, tagged: alone.compactMap { $0.values[metric] }, others: others.compactMap { $0.values[metric] },
                                 seed: TagEffect.seed("\(name) without \(main.name)", metric))
        } : []
        return TagCompanions(companions: companions,
                             alone: Alone(without: main.name, nights: alone.count, others: others.count, differences: differences))
    }

    private static func has(_ name: String, _ night: TagEffect.Night) -> Bool {
        name == weekend ? night.isWeekend : night.tags.contains(name)
    }
}
