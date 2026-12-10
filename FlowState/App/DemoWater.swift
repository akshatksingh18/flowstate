import Foundation
import SwiftData

extension DemoData {
    /// Synthetic water: four glasses through today (only those already past `now`) and three yesterday.
    static func seedWater(_ context: ModelContext, today: Day, now: Date, calendar: Calendar) throws {
        let water = WaterLog(context: context, calendar: calendar)
        let glasses: [(back: Int, hour: Double, millilitres: Double)] = [
            (1, 8, 330), (1, 13, 500), (1, 19.5, 250), (0, 7.5, 330), (0, 10.25, 250), (0, 12.75, 500), (0, 15, 250),
        ]
        for glass in glasses {
            let day = today.adding(days: -glass.back, calendar: calendar)
            let time = day.start(calendar: calendar).addingTimeInterval(glass.hour * 3_600)
            if time <= now { _ = try water.add(glass.millilitres, on: day, now: time) }
        }
    }
}
