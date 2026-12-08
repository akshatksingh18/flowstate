import SwiftUI

/// The add-food sheet's barcode: a scanned code opens the saved food, or is looked up once lookups are
/// allowed, with Open Food Facts' failures in words.
extension FoodAddView {
    func draft(_ code: String) -> Food {
        Food(name: "", barcode: code, nutrientsPerBase: Nutrients())
    }

    func handle(_ code: String) {
        if let food = data.food(barcode: code) {
            if let item = answering {
                settle(item, as: food)
                answering = nil
            } else {
                path.append(.amount(food))
            }
        } else if OpenFoodFacts.isAllowed() {
            lookup(code)
        } else if OpenFoodFacts.hasAnswered() {
            path.append(.newFood(draft(code), .manual))
        } else {
            pendingCode = code
            askConsent = true
        }
    }

    func lookup(_ code: String) {
        looking = true
        Task {
            let route: Route
            do {
                let product = try await OpenFoodFacts.lookup(code)
                route = .newFood(product.draftFood(), .found(needsCheck: product.needsCheck))
            } catch OpenFoodFacts.Failure.notFound {
                route = .newFood(draft(code), .notFound)
            } catch {
                route = .newFood(draft(code), .failed(Self.message(error)))
            }
            looking = false
            path.append(route)
        }
    }

    static func message(_ error: Error) -> String {
        switch error as? OpenFoodFacts.Failure {
        case .badResponse(let status): "Open Food Facts answered with status \(status)."
        case .unreadable: "Open Food Facts sent an answer that couldn't be read."
        case .invalidBarcode: "The barcode wasn't read cleanly."
        case .notAllowed: "Barcode lookup is turned off."
        case .notFound: "Open Food Facts has no record of this barcode."
        case nil: error.localizedDescription
        }
    }
}
