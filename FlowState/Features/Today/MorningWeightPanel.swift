import SwiftUI

/// Today's morning weigh-in: the last weight to step from, the number open to typing, and Save.
struct MorningWeightPanel: View {
    let weight: MorningWeight
    /// Saves the number in the panel's unit.
    let save: (Double) -> Void

    var body: some View {
        Panel("Weight this morning") {
            WeightStepper(weight: weight, save: save)
        }
    }
}
