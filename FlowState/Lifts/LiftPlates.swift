import Foundation

/// Which plates make a barbell load, from the standard sets, heaviest first. Pure.
enum LiftPlates {
    /// The plates of a commercial gym, in the unit; the smallest pair is the finest step.
    static func sizes(_ unit: LoadUnit) -> [Double] {
        switch unit {
        case .lb: [45, 35, 25, 10, 5, 2.5]
        case .kg: [25, 20, 15, 10, 5, 2.5, 1.25]
        }
    }

    /// A standard Olympic bar.
    static func bar(_ unit: LoadUnit) -> Double {
        switch unit {
        case .lb: 45
        case .kg: 20
        }
    }

    /// What goes on one side of the bar; nil when the load isn't a barbell's, or is lighter than the bar.
    static func side(load: Double, mode: LoadMode, unit: LoadUnit) -> Double? {
        guard load.isFinite, load >= 0 else { return nil }
        switch mode {
        case .platesPerSide: return load
        case .total: return load >= bar(unit) ? (load - bar(unit)) / 2 : nil
        case .perHand, .stack, .addedWeight, .weightLoaded, .timed: return nil
        }
    }

    struct Stack: Equatable {
        let size: Double
        let count: Int
    }

    /// The plates for one side, and what they can't make.
    static func plates(_ side: Double, unit: LoadUnit) -> (stacks: [Stack], left: Double) {
        // Whole hundredths, so 2.5s never leave a rounding crumb.
        var left = Int((side * 100).rounded())
        var stacks: [Stack] = []
        for size in sizes(unit) {
            let count = left / Int(size * 100)
            guard count > 0 else { continue }
            stacks.append(Stack(size: size, count: count))
            left -= count * Int(size * 100)
        }
        return (stacks, Double(left) / 100)
    }
}
