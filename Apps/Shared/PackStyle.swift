import SwiftUI
import RepCoachCore

/// The icon and colour a pack wears, on the watch and the phone.
extension WorkoutShelf.Category {
    var tint: Color {
        switch self {
        case .weights, .splits, .muscles, .fullBody, .calisthenics: Theme.volt
        case .runs, .cardio: Theme.ice
        case .circuits: Theme.ember
        case .recovery: Theme.mint
        }
    }
}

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

extension Pack {
    /// The exercises to draw, in order: a list's lifts and a circuit's moves. Ticks and cardio have no motion.
    var motionIds: [String] {
        switch kind {
        case .strength: (items ?? []).filter { $0.kind != .checklist && $0.kind != .percentOfMax }.map(\.exerciseId)
        case .intervals: (intervals?.moves ?? []).compactMap(\.exerciseId)
        case .cardio: []
        }
    }
}
