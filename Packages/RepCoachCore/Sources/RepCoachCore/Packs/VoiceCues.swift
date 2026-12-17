import Foundation

/// One line the watch says: the recorded clip `key` (voice/cues.json), and its words, which Apple's voice says
/// when there is no clip (a move typed by hand).
public struct VoiceLine: Hashable, Sendable {
    public var key: String
    public var words: String

    public init(_ key: String, _ words: String) {
        self.key = key
        self.words = words
    }
}

/// What is said, and when. The watch plays it; nothing else decides the words.
public enum VoiceCues {
    public static let tenLeft = VoiceLine("ten_left", "Ten seconds.")
    public static let restOver = VoiceLine("rest_over", "Rest over.")
    public static let goal = VoiceLine("goal", "Goal reached.")
    public static let fiftyLeft = VoiceLine("fifty_left", "Fifty metres to go.")
    public static let runDone = VoiceLine("run_done", "Run done. Well done.")
    public static let circuitDone = VoiceLine("circuit_done", "Circuit done. Well done.")

    static let getReady = VoiceLine("get_ready", "Get ready.")
    static let next = VoiceLine("next", "Next.")
    static let go = VoiceLine("go", "Go.")
    static let rest = VoiceLine("rest", "Rest.")
    static let changeSides = VoiceLine("change_sides", "Change sides.")
    static let lastRound = VoiceLine("last_round", "Last round.")

    /// How far before a distance rep ends "fifty metres to go" is said.
    public static let warnMeters = 50.0

    /// The seconds to count aloud at the end of something that lasts `seconds`: from five, or from three for
    /// anything short (the get ready, whose move is still being named).
    public static func counts(for seconds: TimeInterval) -> [Int] {
        seconds >= 10 ? [5, 4, 3, 2, 1] : [3, 2, 1]
    }

    /// The last seconds of anything timed; nil for any other second.
    public static func count(_ left: Int) -> VoiceLine? {
        switch left {
        case 5: VoiceLine("five", "Five.")
        case 4: VoiceLine("four", "Four.")
        case 3: VoiceLine("three", "Three.")
        case 2: VoiceLine("two", "Two.")
        case 1: VoiceLine("one", "One.")
        default: nil
        }
    }

    /// Said ten seconds before a timed part of a run ends, ahead of the count: a run coming up is worth
    /// getting ready for.
    public static func warning(before next: RunPart?) -> [VoiceLine] {
        next?.kind == .run ? [tenLeft, getReady] : [tenLeft]
    }

    /// A part of a run starting, in a run of `reps` reps. A recorded line that names a time is only used for
    /// that time.
    public static func start(_ part: RunPart, of reps: Int) -> VoiceLine {
        switch part.kind {
        case .warmUp:
            part.seconds == 600 ? VoiceLine("warmup", "Warm up. Ten minutes, easy.")
                : VoiceLine("warmup_plain", "Warm up.")
        case .run:
            // A run of one stretch has no number to say.
            if reps <= 1 {
                go
            } else if part.rep == reps {
                VoiceLine("run_6_of_6", "Last run. Go.")
            } else if reps == 6 {
                VoiceLine("run_\(part.rep)_of_6", "Run \(part.rep) of 6. Go.")
            } else {
                VoiceLine("run_\(part.rep)", "Run \(part.rep). Go.")
            }
        case .walk:
            part.seconds == 90 ? VoiceLine("walk", "Walk. Ninety seconds.") : VoiceLine("walk_plain", "Walk.")
        case .coolDown:
            part.seconds == 300 ? VoiceLine("cooldown", "Cool down. Five minutes, easy.")
                : VoiceLine("cooldown_plain", "Cool down.")
        }
    }

    /// A step of a circuit of `rounds` rounds starting, after `previous`.
    public static func start(_ step: IntervalStep, after previous: IntervalStep?, rounds: Int) -> [VoiceLine] {
        let move = VoiceLine("move_\(step.move.exerciseId ?? "")", "\(step.move.name).")
        switch step.phase {
        case .ready:
            return [getReady, move]
        case .rest:
            return [rest, next, move]
        case .roundRest:
            let round = step.round == rounds ? lastRound : VoiceLine("round_\(step.round)", "Round \(step.round).")
            return [rest, round, move]
        case .work:
            if step.side == 2 { return [changeSides] }
            // A rest or the get-ready has just named the move.
            if let previous, previous.phase != .work { return [go] }
            return [move, go]
        }
    }
}
