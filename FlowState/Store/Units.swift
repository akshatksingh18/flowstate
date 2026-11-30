import Foundation

extension Preferences {
    /// The unit distances and paces are shown in; they are stored in metres either way.
    enum DistanceUnit: String, Codable, CaseIterable {
        case km, mi

        var metres: Double { self == .km ? 1_000 : 1_609.344 }
    }

    /// The unit food and burned energy are typed and shown in; they are stored in kcal either way.
    enum EnergyUnit: String, Codable, CaseIterable {
        case kcal, kJ

        static let kilojoulesPerKilocalorie = 4.184

        func value(fromKilocalories kilocalories: Double) -> Double {
            self == .kcal ? kilocalories : kilocalories * Self.kilojoulesPerKilocalorie
        }

        func kilocalories(_ value: Double) -> Double { self == .kcal ? value : value / Self.kilojoulesPerKilocalorie }
    }

    var units: Units { Units(distance: distanceUnit ?? .km, energy: energyUnit ?? .kcal) }
}

/// The distance and energy units on screen. Everything computes in metres and kcal; only what is
/// shown and typed converts.
struct Units: Equatable {
    var distance: Preferences.DistanceUnit = .km
    var energy: Preferences.EnergyUnit = .kcal

    /// Seconds per km to seconds per the distance unit.
    func pace(perKilometre seconds: Double) -> Double { seconds * distance.metres / 1_000 }
}
