import Foundation

/// One workout of a day: the gym list, a run or other cardio, or a HIIT/core circuit. Each is recorded as its
/// own session and its own Health workout.
public struct Pack: Codable, Hashable, Identifiable, Sendable {
    public enum Kind: String, Codable, Sendable, CaseIterable {
        /// Exercises logged set by set.
        case strength
        case cardio
        /// Timed or counted moves in rounds.
        case intervals
    }

    /// The day's own gym workout, from plan.json and the user's edits to it. It is on every day.
    public static let mainId = "main"
    /// The day's run as plan.json has it.
    public static let runId = "run"

    public var id: String
    public var name: String
    public var kind: Kind
    /// Cardio only.
    public var activity: CardioActivity?
    public var goalMinutes: Int?
    public var goalKm: Double?
    public var note: String?
    /// Intervals only.
    public var intervals: IntervalWorkout?
    /// A strength pack of the user's own (calisthenics); nil for the gym workout, whose items are the plan day's.
    public var items: [PlanItem]?
    /// A run done in reps.
    public var runIntervals: RunIntervals?
    /// Where All workouts and Packs list it, when the user chose; nil: by its kind and name (`shelf`).
    public var category: WorkoutShelf.Category?
    /// The library id of the workout of the plan, the ready-made ones or the quick starts that this is the user's
    /// own version of, which it takes the place of in All workouts and Packs even if renamed.
    public var basedOn: String?

    public init(id: String, name: String, kind: Kind, activity: CardioActivity? = nil, goalMinutes: Int? = nil,
                goalKm: Double? = nil, note: String? = nil, intervals: IntervalWorkout? = nil,
                items: [PlanItem]? = nil, runIntervals: RunIntervals? = nil, category: WorkoutShelf.Category? = nil,
                basedOn: String? = nil) {
        self.id = id
        self.name = name
        self.kind = kind
        self.activity = activity
        self.goalMinutes = goalMinutes
        self.goalKm = goalKm
        self.note = note
        self.intervals = intervals
        self.items = items
        self.runIntervals = runIntervals
        self.category = category
        self.basedOn = basedOn
    }

    public var isMain: Bool { id == Self.mainId }

    /// What a session of this pack stores as its `activity`.
    public var sessionActivity: String? {
        switch kind {
        case .cardio: activity?.rawValue
        case .intervals: intervals?.style.rawValue
        case .strength: nil
        }
    }

    /// The reps of a run, while it is still a run.
    public var runReps: RunIntervals? { kind == .cardio && activity?.isRun == true ? runIntervals : nil }

    /// "30 min", "5 km", "6 × 400 m", "3 rounds · 5 moves · ~12 min", "6 exercises"; a cardio pack with no goal
    /// says what it records.
    public var summary: String {
        switch kind {
        case .cardio:
            // One stretch is still "30 min" or "5 km", as the plan puts it.
            if let runReps, runReps.reps > 1 { return runReps.title }
            if let goalKm { return "\(Format.weight(goalKm)) km" }
            if let goalMinutes { return "\(goalMinutes) min" }
            return activity?.records ?? "Cardio"
        case .intervals:
            guard let intervals, !intervals.moves.isEmpty else { return "No moves yet" }
            let rounds = intervals.rounds == 1 ? "1 round" : "\(intervals.rounds) rounds"
            let moves = intervals.moves.count == 1 ? "1 move" : "\(intervals.moves.count) moves"
            return "\(rounds) · \(moves) · ~\(IntervalSchedule.estimatedMinutes(intervals)) min"
        case .strength:
            guard let items else { return "" }
            // A warmup ticked off isn't counted as an exercise.
            let trained = items.filter { $0.kind != .checklist }.count
            let count = trained == 0 ? items.count : trained
            return count == 1 ? "1 exercise" : "\(count) exercises"
        }
    }

    /// A new pack's id: "pack-" and its name as a slug, made unique among `taken`.
    public static func newId(name: String, taken: Set<String>) -> String {
        let slug = String(name.lowercased().map { $0.isLetter || $0.isNumber ? $0 : "-" })
            .split(separator: "-", omittingEmptySubsequences: true)
            .joined(separator: "-")
        let base = "pack-" + (slug.isEmpty ? "workout" : String(slug.prefix(40)))
        var id = base
        var suffix = 2
        while taken.contains(id) {
            id = "\(base)-\(suffix)"
            suffix += 1
        }
        return id
    }
}

/// The cardio SpotMe records.
public enum CardioActivity: String, Codable, Sendable, CaseIterable, Identifiable {
    case outdoorRun, indoorRun, outdoorWalk, indoorWalk, indoorCycle, elliptical, stairMaster

    public var id: String { rawValue }

    public var name: String {
        switch self {
        case .outdoorRun: "Outdoor Run"
        case .indoorRun: "Indoor Run"
        case .outdoorWalk: "Outdoor Walk"
        case .indoorWalk: "Indoor Walk"
        case .indoorCycle: "Indoor Cycle"
        case .elliptical: "Elliptical"
        case .stairMaster: "Stair Master"
        }
    }

    /// SF Symbol.
    public var symbol: String {
        switch self {
        case .outdoorRun: "figure.run"
        case .indoorRun: "figure.run.treadmill"
        case .outdoorWalk: "figure.walk"
        case .indoorWalk: "figure.walk.treadmill"
        case .indoorCycle: "figure.indoor.cycle"
        case .elliptical: "figure.elliptical"
        case .stairMaster: "figure.stair.stepper"
        }
    }

    public var isRun: Bool { self == .outdoorRun || self == .indoorRun }
    /// What a session of it keeps, for a pack with no goal.
    public var records: String {
        switch self {
        case .outdoorRun, .outdoorWalk: "Distance and route"
        case .indoorRun, .indoorWalk: "Treadmill"
        case .indoorCycle, .elliptical: "Time and heart rate"
        case .stairMaster: "Time and floors"
        }
    }

    public var isWalk: Bool { self == .outdoorWalk || self == .indoorWalk }
    /// The watch measures distance for runs and walks; a gym bike or cross-trainer gives it none without a sensor.
    public var tracksDistance: Bool { isRun || isWalk }
    public var tracksFloors: Bool { self == .stairMaster }
}

/// A HIIT or core circuit.
public struct IntervalWorkout: Codable, Hashable, Sendable {
    public enum Style: String, Codable, Sendable, CaseIterable, Identifiable {
        case hiit, core

        public var id: String { rawValue }
        public var name: String { self == .hiit ? "HIIT" : "Core" }
    }

    public struct Move: Codable, Hashable, Identifiable, Sendable {
        public var id: UUID
        /// The database's or the plan's exercise, for its figure; nil for a move typed by hand.
        public var exerciseId: String?
        public var name: String
        /// Seconds of work; nil for a counted move.
        public var workSec: Int?
        /// Reps to do before tapping Done; nil for a timed move.
        public var reps: Int?
        public var perSide: Bool?

        public init(id: UUID = UUID(), exerciseId: String? = nil, name: String, workSec: Int? = nil,
                    reps: Int? = nil, perSide: Bool? = nil) {
            self.id = id
            self.exerciseId = exerciseId
            self.name = name
            self.workSec = workSec
            self.reps = reps
            self.perSide = perSide
        }

        /// "30s", "12 reps", "10/side".
        public var amount: String {
            let side = perSide == true
            if let workSec { return "\(workSec)s" + (side ? "/side" : "") }
            guard let reps else { return "" }
            return side ? "\(reps)/side" : "\(reps) reps"
        }
    }

    public var style: Style
    public var moves: [Move]
    /// Between two moves of a round.
    public var restSec: Int
    public var rounds: Int
    /// Between rounds.
    public var roundRestSec: Int

    public init(style: Style, moves: [Move] = [], restSec: Int = 15, rounds: Int = 3, roundRestSec: Int = 60) {
        self.style = style
        self.moves = moves
        self.restSec = restSec
        self.rounds = rounds
        self.roundRestSec = roundRestSec
    }
}
