import Foundation

/// One stretch of an interval workout: getting ready, a move, or a rest.
public struct IntervalStep: Hashable, Sendable {
    public enum Phase: Hashable, Sendable {
        case ready, work, rest, roundRest
    }

    public var phase: Phase
    /// The move being done; while getting ready or resting, the one coming next.
    public var move: IntervalWorkout.Move
    /// 1-based round the move belongs to.
    public var round: Int
    /// 0-based place of the move in the round.
    public var index: Int
    /// How long the step lasts; nil for a counted move, which waits for Done.
    public var seconds: Int?
    /// A timed move done each side is two steps: 1, then 2. Nil for any other.
    public var side: Int?
}

/// The steps of an interval workout, in order. The watch walks through them; nothing else decides the timing.
public enum IntervalSchedule {
    /// Seconds to get ready before the first move.
    public static let readySec = 5
    /// What one rep is taken to last, for the estimate only.
    static let secondsPerRep = 3

    /// Get ready, then every move of every round with the rests between. There is no rest after a round's last
    /// move (the round's own rest follows) and none after the very last move. A rest of 0 is left out.
    public static func steps(for workout: IntervalWorkout, ready: Int = readySec) -> [IntervalStep] {
        guard let first = workout.moves.first, workout.rounds > 0 else { return [] }
        var steps: [IntervalStep] = []
        if ready > 0 {
            steps.append(IntervalStep(phase: .ready, move: first, round: 1, index: 0, seconds: ready))
        }
        for round in 1...workout.rounds {
            for (index, move) in workout.moves.enumerated() {
                // Each side of a timed move has its own clock; a counted one says "/side" and waits for Done.
                let sides: [Int?] = move.workSec != nil && move.perSide == true ? [1, 2] : [nil]
                for side in sides {
                    steps.append(IntervalStep(phase: .work, move: move, round: round, index: index,
                                              seconds: move.workSec, side: side))
                }
                if index + 1 < workout.moves.count {
                    if workout.restSec > 0 {
                        steps.append(IntervalStep(phase: .rest, move: workout.moves[index + 1], round: round,
                                                  index: index + 1, seconds: workout.restSec))
                    }
                } else if round < workout.rounds, workout.roundRestSec > 0 {
                    steps.append(IntervalStep(phase: .roundRest, move: first, round: round + 1, index: 0,
                                              seconds: workout.roundRestSec))
                }
            }
        }
        return steps
    }

    /// Rounds with every move done, given the number of moves completed.
    public static func rounds(completed workSteps: Int, of workout: IntervalWorkout) -> Int {
        guard !workout.moves.isEmpty else { return 0 }
        return min(workout.rounds, max(0, workSteps) / workout.moves.count)
    }

    /// Both sides of a per-side move take time (a timed one has a step for each).
    public static func estimatedSeconds(_ workout: IntervalWorkout) -> Int {
        steps(for: workout, ready: 0).reduce(0) { total, step in
            let sides = step.phase == .work && step.seconds == nil && step.move.perSide == true ? 2 : 1
            return total + (step.seconds ?? (step.move.reps ?? 0) * secondsPerRep) * sides
        }
    }

    /// Never less than 1.
    public static func estimatedMinutes(_ workout: IntervalWorkout) -> Int {
        max(1, Int((Double(estimatedSeconds(workout)) / 60).rounded()))
    }
}
