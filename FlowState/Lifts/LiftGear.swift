import Foundation

/// The plates you have and the steps your dumbbells and machines come in, so a suggested load is one
/// you can load. Plates are sizes, with as many of each as needed. Nothing chosen keeps the usual
/// steps. Pure.
struct LiftGear: Equatable {
    /// Plate sizes, by `LoadUnit`; none is a commercial gym's (`LiftPlates.sizes`).
    var plates: [String: [Double]]?
    /// The jump between dumbbells and between a machine's pins, by `LoadUnit`; none is `LiftPlan.loadStep`.
    var dumbbellStep: [String: Double]?
    var machineStep: [String: Double]?

    /// The plates Settings offers.
    static func plateChoices(_ unit: LoadUnit) -> [Double] {
        switch unit {
        case .lb: [55, 45, 35, 25, 15, 10, 5, 2.5, 1.25]
        case .kg: [25, 20, 15, 10, 5, 2.5, 2, 1.25, 1, 0.5]
        }
    }

    static func stepChoices(_ unit: LoadUnit) -> [Double] {
        switch unit {
        case .lb: [2.5, 5, 10, 15, 20]
        case .kg: [1, 2, 2.5, 4, 5, 7, 10]
        }
    }

    func sizes(_ unit: LoadUnit) -> [Double] {
        guard let own = plates?[unit.rawValue], !own.isEmpty else { return LiftPlates.sizes(unit) }
        return own.sorted(by: >)
    }

    func dumbbells(_ unit: LoadUnit) -> Double { dumbbellStep?[unit.rawValue] ?? LiftPlan.loadStep(unit) }
    func machines(_ unit: LoadUnit) -> Double { machineStep?[unit.rawValue] ?? LiftPlan.loadStep(unit) }

    /// Adds or takes out a plate size. The last one stays, and a commercial gym's set is stored as none.
    mutating func toggle(_ size: Double, _ unit: LoadUnit) {
        var sizes = Set(self.sizes(unit))
        if sizes.remove(size) == nil { sizes.insert(size) }
        guard !sizes.isEmpty else { return }
        var all = plates ?? [:]
        all[unit.rawValue] = sizes == Set(LiftPlates.sizes(unit)) ? nil : sizes.sorted(by: >)
        plates = all.isEmpty ? nil : all
    }

    mutating func setDumbbells(_ step: Double, _ unit: LoadUnit) { dumbbellStep = Self.with(step, unit, in: dumbbellStep) }
    mutating func setMachines(_ step: Double, _ unit: LoadUnit) { machineStep = Self.with(step, unit, in: machineStep) }

    private static func with(_ step: Double, _ unit: LoadUnit, in steps: [String: Double]?) -> [String: Double]? {
        var all = steps ?? [:]
        all[unit.rawValue] = step == LiftPlan.loadStep(unit) ? nil : step
        return all.isEmpty ? nil : all
    }

    /// The smallest jump of a load entered this way.
    func step(_ mode: LoadMode, _ unit: LoadUnit) -> Double {
        switch mode {
        case .perHand: dumbbells(unit)
        case .stack: machines(unit)
        case .platesPerSide, .weightLoaded, .addedWeight, .total, .timed: LiftPlan.loadStep(unit)
        }
    }

    /// How far − and + really move this load; the usual step where one of them can't.
    func jump(_ load: Double?, up: Bool, mode: LoadMode, unit: LoadUnit) -> Double {
        let load = load ?? 0
        let moved = abs(stepped(load, up: up, mode: mode, unit: unit) - load)
        return moved > 0 ? moved : step(mode, unit)
    }

    /// The load one step up or down, never below zero: with your own plates, the nearest one at
    /// least a usual step away that they make.
    func stepped(_ load: Double, up: Bool, mode: LoadMode, unit: LoadUnit) -> Double {
        let step = self.step(mode, unit)
        let target = max(0, load + (up ? step : -step))
        return loadable(target, up: up, mode: mode, unit: unit) ?? target
    }

    /// `load` rounded to one that can be loaded: the unit's step, or the nearest your own plates make.
    func rounded(_ load: Double, mode: LoadMode, unit: LoadUnit) -> Double {
        let step = self.step(mode, unit)
        let plain = max(0, (load / step).rounded() * step)
        guard let under = loadable(max(0, load), up: false, mode: mode, unit: unit),
              let over = loadable(max(0, load), up: true, mode: mode, unit: unit) else { return plain }
        return over - load < load - under ? over : under
    }

    /// The nearest load at or past `target` that your own plates make; nil where they aren't what
    /// decides: none chosen, another kind of load, or a total lighter than the bar.
    private func loadable(_ target: Double, up: Bool, mode: LoadMode, unit: LoadUnit) -> Double? {
        guard plates?[unit.rawValue] != nil, target.isFinite else { return nil }
        let sizes = self.sizes(unit)
        switch mode {
        case .platesPerSide, .weightLoaded:
            return LiftPlates.nearest(target, up: up, sizes: sizes)
        case .total:
            let bar = LiftPlates.bar(unit)
            guard target >= bar else { return nil }
            return bar + 2 * LiftPlates.nearest((target - bar) / 2, up: up, sizes: sizes)
        case .perHand, .stack, .addedWeight, .timed:
            return nil
        }
    }
}

extension Preferences {
    /// The weights chosen in Settings.
    var gear: LiftGear {
        get { LiftGear(plates: plateSizes, dumbbellStep: dumbbellSteps, machineStep: machineSteps) }
        set {
            plateSizes = newValue.plates
            dumbbellSteps = newValue.dumbbellStep
            machineSteps = newValue.machineStep
        }
    }
}
