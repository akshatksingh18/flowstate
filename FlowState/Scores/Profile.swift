import Foundation

/// Who the formulas are for: date of birth, biological sex and height from Apple Health. Each
/// stays nil when Health has no value or no access.
struct Profile: Equatable {
    enum Sex: String, Codable {
        case female, male
    }

    var birthday: Day?
    var sex: Sex?
    /// cm, the latest height in Health
    var heightCentimeters: Double?

    /// Whole years on `day`.
    func age(on day: Day) -> Int? {
        guard let birthday else { return nil }
        let hadBirthday = (day.month, day.day) >= (birthday.month, birthday.day)
        return day.year - birthday.year - (hadBirthday ? 0 : 1)
    }
}
