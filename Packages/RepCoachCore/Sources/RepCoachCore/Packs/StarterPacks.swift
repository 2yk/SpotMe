import Foundation

extension Pack {
    /// Packs to start from in the editor. They are on no day until the user saves a copy. Every move is rated 0 or
    /// 1 for the lower back in the exercise database (pinned by a test).
    public static var starters: [Pack] {
        func move(_ id: String, _ name: String, seconds: Int? = nil, reps: Int? = nil,
                  perSide: Bool? = nil) -> IntervalWorkout.Move {
            IntervalWorkout.Move(exerciseId: id, name: name, workSec: seconds, reps: reps, perSide: perSide)
        }
        return [
            Pack(id: "starter-core", name: "Core Circuit", kind: .intervals,
                 intervals: IntervalWorkout(style: .core, moves: [
                    move("dead-bug", "Dead Bug", reps: 10, perSide: true),
                    move("bird-dog", "Bird-Dog", reps: 10, perSide: true),
                    move("side-plank", "Side Plank", seconds: 30, perSide: true),
                    move("reverse-crunch", "Reverse Crunch", reps: 12),
                    move("toe-touches", "Toe Touches", reps: 15),
                 ], restSec: 15, rounds: 3, roundRestSec: 60)),
            Pack(id: "starter-hiit", name: "HIIT 30/30", kind: .intervals,
                 intervals: IntervalWorkout(style: .hiit, moves: [
                    move("bodyweight-squat", "Bodyweight Squat", seconds: 30),
                    move("push-up", "Push-Up", seconds: 30),
                    move("bodyweight-reverse-lunge", "Bodyweight Reverse Lunge", seconds: 30),
                    move("bodyweight-split-squat", "Bodyweight Split Squat", seconds: 30),
                 ], restSec: 30, rounds: 4, roundRestSec: 60)),
        ]
    }
}
