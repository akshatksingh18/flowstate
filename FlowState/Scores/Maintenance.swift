import Foundation

/// The day's maintenance calories, a formula estimate labelled as one: BMR + walking + running +
/// digestion. It never moves the calorie goal. Rules and sources: architecture.md, Scores.
struct Maintenance: Equatable {
    static let version = 1
    /// kcal per kg per km walked: ACSM's net walking cost.
    static let walkingCost = 0.5
    /// kcal per kg per metre run (0.005 × 0.2) and per metre climbed on a run (0.005 × 0.9).
    static let runningCost = 0.001
    static let climbingCost = 0.0045

    let bmr: Double
    let walking: Double
    let running: Double
    let digestion: Double
    /// km walked outside running workouts; nil when Health had no distance.
    let walkingKilometres: Double?
    let runKilometres: Double
    /// kcal, Apple's active plus basal energy, shown beside the estimate; nil unless both are known.
    let appleEnergy: Double?
    /// kcal Apple counted for the day's other workouts (lifting included), shown beside it, never
    /// added; nil without such a workout.
    let otherWorkoutEnergy: Double?

    var total: Double { bmr + walking + running + digestion }

    /// Mifflin–St Jeor.
    static func bmr(kilograms: Double, centimetres: Double, age: Int, sex: Profile.Sex) -> Double {
        10 * kilograms + 6.25 * centimetres - 5 * Double(age) + (sex == .male ? 5 : -161)
    }

    /// `kilograms` is the seven-day mean weigh-in; `digestion` is the day's food
    /// (`Nutrients.digestionEnergy`, summed).
    static func estimate(
        _ day: Day, inputs: DailyInputs?, kilograms: Double?, profile: Profile, digestion: Double
    ) -> ScoreOutcome<Maintenance> {
        guard let kilograms else { return .waiting(.missing("a weigh-in in the last 7 days")) }
        guard let centimetres = profile.heightCentimeters else { return .waiting(.missing("height in Apple Health")) }
        guard let age = profile.age(on: day) else { return .waiting(.missing("date of birth in Apple Health")) }
        guard let sex = profile.sex else { return .waiting(.missing("biological sex in Apple Health")) }

        let workouts = inputs?.workouts ?? []
        let runs = workouts.filter(\.isRun)
        let runMetres = runs.compactMap(\.distance).reduce(0, +)
        let climbMetres = runs.compactMap(\.elevationGain).reduce(0, +)
        let walkingKilometres = inputs?.walkingRunningDistance.map { max(0, $0 - runMetres) / 1000 }
        let others = workouts.filter { !$0.isRun }.compactMap(\.activeEnergy)
        var apple: Double?
        if let active = inputs?.activeEnergy, let basal = inputs?.basalEnergy { apple = active + basal }
        return .ready(Maintenance(
            bmr: bmr(kilograms: kilograms, centimetres: centimetres, age: age, sex: sex),
            walking: walkingCost * kilograms * (walkingKilometres ?? 0),
            running: kilograms * (runningCost * runMetres + climbingCost * climbMetres),
            digestion: digestion,
            walkingKilometres: walkingKilometres,
            runKilometres: runMetres / 1000,
            appleEnergy: apple,
            otherWorkoutEnergy: others.isEmpty ? nil : others.reduce(0, +)
        ))
    }
}
