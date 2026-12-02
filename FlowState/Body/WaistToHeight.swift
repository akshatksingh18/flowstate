import Foundation

/// Waist at the navel divided by height. Under half the height (0.5) is the common guide; it
/// follows belly fat, which BMI misses. Only ever a number and a distance from that guide, never a
/// verdict. Rules and sources: scores.md.
enum WaistToHeight {
    static let guide = 0.5
    static let centimetresPerInch = 2.54

    /// nil without a plausible waist or height.
    static func ratio(waistInches: Double, heightCentimetres: Double) -> Double? {
        guard waistInches.isFinite, waistInches > 0, heightCentimetres.isFinite, heightCentimetres > 0 else { return nil }
        return waistInches * centimetresPerInch / heightCentimetres
    }

    /// Inches the waist is under half the height; negative when over.
    static func underHalf(waistInches: Double, heightCentimetres: Double) -> Double {
        heightCentimetres / centimetresPerInch * guide - waistInches
    }
}
