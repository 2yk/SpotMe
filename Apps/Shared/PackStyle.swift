import SwiftUI
import RepCoachCore

/// The icon and colour a pack wears, on the watch and the phone.
extension Pack {
    var symbol: String {
        switch kind {
        case .cardio: activity?.symbol ?? "figure.run"
        case .intervals: intervals?.style == .core ? "figure.core.training" : "figure.highintensity.intervaltraining"
        case .strength: isMain ? "dumbbell.fill" : "figure.strengthtraining.functional"
        }
    }

    var tint: Color {
        switch kind {
        case .cardio: Theme.ice
        case .intervals: Theme.ember
        case .strength: Theme.volt
        }
    }
}
