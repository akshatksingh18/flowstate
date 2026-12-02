import Foundation

extension ScreenData {
    /// Every food entry, weigh-in, tape session and lift set, as the spreadsheet export's four files.
    func spreadsheet(calendar: Calendar = .current) -> Spreadsheet? {
        let length = preferences.length
        return read("Your logs") { context in
            let body = BodyLog(context: context, calendar: calendar)
            let lifts = LiftLog(context: context)
            let workouts = try lifts.finished() + [lifts.active()].compactMap { $0 }
            return Spreadsheet.make(food: try RecordStore<FoodEntry>(context: context).all(), weights: try body.readings(),
                                    measurements: try body.measurements(), workouts: workouts, length: length, calendar: calendar)
        }
    }
}
