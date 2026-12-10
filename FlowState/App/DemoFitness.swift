import Foundation

extension DemoData {
    /// A year of synthetic Watch readings for the Fitness page: cardio fitness about weekly, rising
    /// from 42 to about 44.5, and heart-rate recovery after about three workouts a week.
    static func fitness(now: Date) -> FitnessReader.Readings {
        let day = 86_400.0
        let vo2 = stride(from: 364, through: 2, by: -7).map { back -> FitnessPoint in
            let progress = 1 - Double(back) / 364
            return FitnessPoint(date: now.addingTimeInterval(-Double(back) * day),
                                value: ((42 + 2.5 * progress + 0.4 * sin(Double(back) / 9)) * 10).rounded() / 10)
        }
        let recovery = stride(from: 360, through: 1, by: -2).compactMap { back -> FitnessPoint? in
            guard back % 7 != 0 else { return nil }
            let progress = 1 - Double(back) / 360
            return FitnessPoint(date: now.addingTimeInterval(-Double(back) * day + 18 * 3_600),
                                value: (23 + 4 * progress + 2.5 * sin(Double(back) * 1.7)).rounded())
        }
        let walking = stride(from: 364, through: 1, by: -1).compactMap { back -> FitnessPoint? in
            guard back % 9 != 0 else { return nil }
            let progress = 1 - Double(back) / 364
            return FitnessPoint(date: now.addingTimeInterval(-Double(back) * day + 20 * 3_600),
                                value: (103 - 5 * progress + 1.8 * sin(Double(back) * 1.3) + 0.8 * sin(Double(back) * 0.4)).rounded())
        }
        return FitnessReader.Readings(vo2Max: vo2, recovery: recovery, walking: walking)
    }
}
