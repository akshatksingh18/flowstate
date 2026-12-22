import Foundation

/// An explicit journal entry. Never counted as nutrition, a weigh-in or a Health sample.
struct PersonalNote: StoredValue {
    enum Category: String, Codable, CaseIterable {
        case meal = "Meal note"
        case memory = "Highlight"
        case helped = "What helps"
        case message = "From me"
        case idea = "Foods I enjoy"
        case activity = "A calming activity"
        case companion = "Someone I trust"

        var prompt: String {
            switch self {
            case .meal: "What did you enjoy?"
            case .memory: "Something worth remembering"
            case .helped: "What helped you feel supported?"
            case .message: "What would you like to hear next time?"
            case .idea: "A favourite meal or snack"
            case .activity: "What helps you feel settled?"
            case .companion: "A first name or nickname to remember"
            }
        }
    }

    static let kind = "personalNote"
    var id = UUID()
    let date: Date
    let day: Day
    let category: Category
    var text: String
    let timed: Bool

    init(_ category: Category, day: Day, now: Date = .now, text: String = "") {
        self.category = category
        self.day = day
        self.timed = day == Day(now)
        self.date = day == Day(now) ? now : day.start()
        self.text = text
    }

    var trimmed: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }
    var inReplay: Bool { timed && (category == .meal || category == .memory) }
    func matches(_ search: String) -> Bool {
        let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
        return query.isEmpty || text.localizedStandardContains(query) || category.rawValue.localizedStandardContains(query)
    }
}
