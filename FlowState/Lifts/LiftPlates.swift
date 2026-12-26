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

    /// The plates for one side, and what they can't make. `sizes` are the ones there are, heaviest first.
    static func plates(_ side: Double, unit: LoadUnit, sizes: [Double]? = nil) -> (stacks: [Stack], left: Double) {
        let sizes = sizes ?? self.sizes(unit)
        guard side.isFinite, side <= most else { return ([], side) }
        let whole = hundredths(side)
        let makes = reachable(whole / grain, sizes)
        let made = makes.lastIndex(of: true) ?? 0
        var left = made
        var stacks: [Stack] = []
        // The heaviest plate that still leaves something the others make: 30 without 5s is 10 + 10 + 10, not 25.
        for size in sizes {
            let weight = hundredths(size) / grain
            var count = 0
            while weight > 0, left >= weight, makes[left - weight] {
                left -= weight
                count += 1
            }
            if count > 0 { stacks.append(Stack(size: size, count: count)) }
        }
        return (stacks, Double(whole - made * grain) / 100)
    }

    /// The nearest weight at or past `side` that `sizes` make, up or down.
    static func nearest(_ side: Double, up: Bool, sizes: [Double]) -> Double {
        guard let smallest = sizes.min(), smallest > 0 else { return 0 }
        guard side.isFinite, side <= most else { return side }
        let wanted = max(0, hundredths(side))
        let first = up ? (wanted + grain - 1) / grain : wanted / grain
        // The smallest plate alone always makes one within its own weight.
        let makes = reachable(first + (up ? hundredths(smallest) / grain : 0), sizes)
        let found = up ? makes[first...].firstIndex(of: true) : makes.lastIndex(of: true)
        return Double((found ?? 0) * grain) / 100
    }

    /// Weights are counted in quarters, in whole hundredths, so 2.5s never leave a rounding crumb.
    private static let grain = 25

    /// No side of a bar holds more; a number typed past it is left as it is.
    private static let most = 5_000.0

    private static func hundredths(_ value: Double) -> Int { Int((value * 100).rounded()) }

    /// Which weights, in quarters up to `top`, the plates add up to exactly.
    private static func reachable(_ top: Int, _ sizes: [Double]) -> [Bool] {
        var makes = [Bool](repeating: false, count: top + 1)
        makes[0] = true
        for weight in sizes.map({ hundredths($0) / grain }) where weight > 0 && weight <= top {
            for total in weight...top where makes[total - weight] { makes[total] = true }
        }
        return makes
    }
}
