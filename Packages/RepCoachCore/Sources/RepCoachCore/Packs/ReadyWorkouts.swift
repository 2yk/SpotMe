import Foundation

/// A workout to start on any day: push, pull or legs, one muscle, or the whole body. It takes the plan's own
/// exercise where the plan has it, with its sets, reps and rest, so that the two share one history; the rest come
/// from the exercise database. Every move the plan doesn't have is rated 0 or 1 for the lower back (pinned by a test).
public struct ReadyWorkout: Equatable, Sendable {
    public var category: WorkoutShelf.Category
    public var pack: Pack
}

extension ReadyWorkout {
    private static let recipes: [(category: WorkoutShelf.Category, key: String, name: String, moves: [String])] = [
        (.splits, "push", "Push", [
            "barbell-bench-press", "seated-db-shoulder-press", "incline-db-press", "cable-lateral-raise",
            "rope-pushdown", "overhead-cable-extension"]),
        (.splits, "pull", "Pull", [
            "weighted-pull-ups", "chest-supported-t-bar-row", "lat-pulldown", "face-pulls", "barbell-curl",
            "hammer-curl"]),
        (.splits, "legs", "Legs", [
            "hack-squat", "hip-thrust", "bulgarian-split-squat-dbs", "lying-hamstring-curl", "leg-extension",
            "standing-calf-raise"]),
        (.muscles, "chest", "Chest", [
            "barbell-bench-press", "incline-db-press", "machine-chest-press", "low-to-high-cable-fly", "pec-deck-fly",
            "push-up"]),
        (.muscles, "back", "Back", [
            "weighted-pull-ups", "chest-supported-t-bar-row", "lat-pulldown", "seated-cable-row",
            "single-arm-cable-row", "straight-arm-pulldown"]),
        (.muscles, "shoulders", "Shoulders", [
            "seated-barbell-press", "machine-shoulder-press", "cable-lateral-raise", "reverse-pec-deck", "face-pulls",
            "cable-external-rotation"]),
        (.muscles, "arms", "Arms", [
            "barbell-curl", "rope-pushdown", "incline-db-curl", "overhead-cable-extension", "hammer-curl",
            "ez-bar-skull-crusher"]),
        (.muscles, "glutes", "Glutes & Hamstrings", [
            "hip-thrust", "lying-hamstring-curl", "seated-leg-curl", "cable-pull-through", "cable-glute-kickback",
            "machine-hip-abduction"]),
        (.muscles, "core", "Core", [
            "hanging-leg-raise", "pallof-press", "dead-bug", "side-plank", "reverse-crunch", "bird-dog"]),
        (.fullBody, "full", "Full Body", [
            "hack-squat", "barbell-bench-press", "chest-supported-t-bar-row", "seated-db-shoulder-press",
            "hip-thrust", "hanging-leg-raise"]),
        (.fullBody, "upper", "Upper Body", [
            "incline-db-press", "lat-pulldown", "seated-db-shoulder-press", "seated-cable-row", "barbell-curl",
            "rope-pushdown"]),
        (.fullBody, "dumbbells", "Dumbbells Only", [
            "goblet-squat", "db-bench-press", "chest-supported-db-row", "seated-db-shoulder-press", "reverse-lunge",
            "db-curl", "db-lying-extension"]),
    ]

    /// Sets, reps (seconds for a hold) and rest for the moves the plan doesn't have.
    private static let prescriptions: [String: (sets: Int, low: Int, high: Int, rest: Int)] = [
        "seated-db-shoulder-press": (3, 8, 12, 90),
        "lat-pulldown": (3, 10, 12, 90),
        "leg-extension": (3, 12, 15, 60),
        "machine-chest-press": (3, 8, 12, 90),
        "pec-deck-fly": (3, 12, 15, 60),
        "seated-cable-row": (3, 10, 12, 90),
        "straight-arm-pulldown": (3, 12, 15, 60),
        "machine-shoulder-press": (3, 8, 12, 90),
        "ez-bar-skull-crusher": (3, 8, 12, 75),
        "seated-leg-curl": (3, 10, 12, 75),
        "cable-pull-through": (3, 12, 15, 75),
        "cable-glute-kickback": (3, 12, 15, 60),
        "pallof-press": (3, 10, 12, 45),
        "dead-bug": (3, 8, 10, 45),
        "side-plank": (3, 20, 40, 45),
        "reverse-crunch": (3, 10, 15, 45),
        "goblet-squat": (3, 10, 12, 90),
        "db-bench-press": (3, 8, 12, 90),
        "chest-supported-db-row": (3, 8, 12, 90),
        "reverse-lunge": (3, 8, 10, 90),
        "db-curl": (3, 10, 12, 60),
        "db-lying-extension": (3, 10, 12, 60),
    ]

    /// - Parameter plan: the plan as the user has it.
    public static func all(plan: Plan, database: ExerciseDatabase? = .shared) -> [ReadyWorkout] {
        let planned = Dictionary(plan.days.flatMap(\.items).map { ($0.exerciseId, $0) },
                                 uniquingKeysWith: { first, _ in first })
        return recipes.map { recipe in
            func checklist(_ name: String, _ time: String) -> PlanItem {
                PlanItem(name: name, exerciseId: "ready-\(name.lowercased())", group: name, display: time,
                         kind: .checklist)
            }
            let moves = recipe.moves.compactMap { id -> PlanItem? in
                if var item = planned[id] {
                    item.group = recipe.name
                    item.supersetGroup = nil
                    return item
                }
                guard let exercise = database?.exercise(id: id), let dose = prescriptions[id] else { return nil }
                return item(exercise, group: recipe.name, dose: dose)
            }
            return ReadyWorkout(category: recipe.category, pack: Pack(
                id: "ready-\(recipe.key)", name: recipe.name, kind: .strength,
                items: [checklist("Warmup", "8 min")] + moves + [checklist("Stretch", "5 min")]))
        }
    }

    private static func item(_ exercise: DatabaseExercise, group: String,
                             dose: (sets: Int, low: Int, high: Int, rest: Int)) -> PlanItem {
        var item = PlanItem(database: exercise)
        let timed = item.kind == .timed
        item.group = group
        item.note = exercise.cue
        item.display = "\(dose.sets) × \(dose.low)–\(dose.high)\(timed ? "s" : "")"
        item.sets = dose.sets
        item.restSec = dose.rest
        if timed {
            item.secMin = dose.low
            item.secMax = dose.high
        } else {
            item.repMin = dose.low
            item.repMax = dose.high
        }
        if item.kind == .weighted { item.sessionsAtTopToProgress = 1 }
        return item
    }
}
