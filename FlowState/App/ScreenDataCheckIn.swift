import Foundation

/// The weekly goal check-in's answers: using its suggestion, or leaving the goal as it is.
extension ScreenData {
    /// Sets the food goal's calories to the suggestion from `day` and marks the week answered.
    /// Returns what puts both back, or nil when it failed.
    func use(_ checkIn: GoalCheckIn, on day: Day) -> (@MainActor () -> Bool)? {
        guard let suggested = checkIn.suggested,
              let replaced = made("Saving the goal", { try FoodLog(context: $0).setEnergy(suggested, from: day) })
        else { return nil }
        let answered = preferences.checkInWeek
        setPreferences { $0.checkInWeek = checkIn.week }
        return { [weak self] in
            guard let self, made("Undoing it", { try FoodLog(context: $0).restoreGoal(replaced, on: day) }) != nil else { return false }
            return setPreferences { $0.checkInWeek = answered }
        }
    }

    /// Hides the check-in until next week; the goal stays as it is.
    func dismiss(_ checkIn: GoalCheckIn) {
        setPreferences { $0.checkInWeek = checkIn.week }
    }
}
