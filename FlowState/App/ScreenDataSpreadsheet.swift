import Foundation

extension ScreenData {
    /// Every food entry, glass of water, weigh-in, tape session, lift set and night's tags, as the spreadsheet export's six files.
    func spreadsheet(calendar: Calendar = .current) -> Spreadsheet? {
        let length = preferences.length
        return read("Your logs") { context in
            let body = BodyLog(context: context, calendar: calendar)
            let lifts = LiftLog(context: context)
            let workouts = try lifts.finished() + [lifts.active()].compactMap { $0 }
            return Spreadsheet.make(food: try RecordStore<FoodEntry>(context: context).all(), weights: try body.readings(),
                                    measurements: try body.measurements(), workouts: workouts,
                                    tags: try TagLog(context: context, calendar: calendar).all(),
                                    water: try RecordStore<WaterDrink>(context: context).all(), length: length, calendar: calendar)
        }
    }
}
