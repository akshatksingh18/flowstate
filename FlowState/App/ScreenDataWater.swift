import Foundation

/// Water on Food: the day's drinks, a one-tap add with Undo, and deleting one.
extension ScreenData {
    func water(on day: Day, calendar: Calendar = .current) -> [WaterDrink] {
        read("Water") { try WaterLog(context: $0, calendar: calendar).drinks(on: day) } ?? []
    }

    /// Adds a drink; returns what takes it back, or nil when it failed.
    func addWater(_ millilitres: Double, on day: Day, now: Date = .now, calendar: Calendar = .current) -> (@MainActor () -> Bool)? {
        guard let drink = made("Saving the water", { try WaterLog(context: $0, calendar: calendar).add(millilitres, on: day, now: now) })
        else { return nil }
        return { [weak self] in self?.deleteWater(drink.id) ?? false }
    }

    @discardableResult
    func deleteWater(_ id: UUID) -> Bool {
        write("Deleting the water") { try WaterLog(context: $0).delete(id) }
    }
}
