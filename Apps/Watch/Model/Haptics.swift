import WatchKit

enum Haptics {
    enum Event {
        case logged, restWarning, restOver, holdMark, exerciseDone
        /// − or + on the set screen.
        case step
        /// Intervals: the last three seconds, a move starting, a rest starting, the whole thing done.
        case tick, work, rest, done
        /// Cardio: the time or distance goal is reached.
        case goal
    }

    static func play(_ event: Event) {
        let type: WKHapticType = switch event {
        case .logged: .success
        case .restWarning: .notification
        case .restOver: .start
        case .holdMark: .directionUp
        case .exerciseDone: .success
        case .step: .click
        case .tick: .click
        case .work: .start
        case .rest: .stop
        case .done: .success
        case .goal: .notification
        }
        WKInterfaceDevice.current().play(type)
    }
}
