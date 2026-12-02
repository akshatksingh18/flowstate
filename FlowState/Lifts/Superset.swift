import Foundation

/// Something that can be paired with one other of its list as a superset: both carry the same `pair`.
protocol Pairable: Identifiable where ID == UUID {
    var pair: UUID? { get set }
}

extension LiftExercise: Pairable {}
extension LiftSplit.Exercise: Pairable {}

/// Supersets: two exercises done back to back, with no rest between them and the rest after both.
/// They keep a session's volume and gains in less time (Sports Medicine 2025,
/// doi:10.1007/s40279-025-02176-8). Pure.
enum Superset {
    /// The other exercise of `item`'s pair, if it has one in `list`.
    static func partner<T: Pairable>(of item: T, in list: [T]) -> T? {
        guard let pair = item.pair else { return nil }
        return list.first { $0.id != item.id && $0.pair == pair }
    }

    /// Pairs the item at `index` with the one after it, taking both out of any pair they were in.
    static func pairWithNext<T: Pairable>(_ list: inout [T], at index: Int) {
        guard list.indices.contains(index), list.indices.contains(index + 1) else { return }
        unpair(&list, at: index)
        unpair(&list, at: index + 1)
        let pair = UUID()
        list[index].pair = pair
        list[index + 1].pair = pair
    }

    /// Ends the pair the item at `index` is in.
    static func unpair<T: Pairable>(_ list: inout [T], at index: Int) {
        guard list.indices.contains(index), let pair = list[index].pair else { return }
        for other in list.indices where list[other].pair == pair { list[other].pair = nil }
    }

    /// Drops the mark from an item whose partner has left the list.
    static func tidy<T: Pairable>(_ list: inout [T]) {
        for index in list.indices where list[index].pair != nil && partner(of: list[index], in: list) == nil {
            list[index].pair = nil
        }
    }
}
