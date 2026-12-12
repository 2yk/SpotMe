import Foundation
import SwiftData

/// One day's training. Created when the first item of the day is logged.
@Model
public final class WorkoutSession {
    @Attribute(.unique) public var id: UUID
    /// When the session started.
    public var date: Date
    /// Key of the plan day being trained, e.g. "monday". Usually today's weekday, but any day can be trained.
    public var dayKey: String
    /// Deload sessions are kept but left out of progression history.
    public var isDeload: Bool
    public var healthKitWorkoutId: UUID?
    /// Set when the workout is finished.
    public var endedAt: Date?
    /// How hard the workout was, 1 to 10, asked for after Finish. nil: not given.
    public var effort: Int?
    /// Seconds the Health workout(s) of this session ran, added up over every Finish (Start again adds a part).
    /// nil: not recorded (older sessions, or no Health workout).
    public var activeSeconds: Double?
    /// Active kilocalories of the Health workout(s), added up the same way.
    public var energyKcal: Double?
    /// Average heart rate over the Health workout(s), weighted by their time.
    public var averageHeartRate: Double?
    /// Every Health workout saved for this session, comma-separated: Finish saves one, Start again and a second
    /// Finish another. Discard deletes them all from Health. (`healthKitWorkoutId` is the latest.)
    public var savedWorkoutIdList: String?

    // A session of a pack other than the day's gym workout. All nil on a gym session.

    /// The pack's id ("run", "pack-…"); nil: the day's gym workout.
    public var packId: String?
    /// `Pack.Kind`'s raw value.
    public var packKind: String?
    /// The pack's name when it was done, so History can name it after it is renamed or deleted.
    public var packName: String?
    /// Cardio: `CardioActivity`'s raw value. Intervals: "hiit" or "core".
    public var activity: String?
    public var distanceMeters: Double?
    /// Floors climbed.
    public var floors: Int?
    /// Intervals: rounds with every move done.
    public var roundsDone: Int?
    /// Intervals: the pack as it was done, JSON.
    public var packData: Data?

    @Relationship(deleteRule: .cascade, inverse: \ExerciseLog.session)
    public var logs: [ExerciseLog] = []

    public init(id: UUID = UUID(), date: Date = .now, dayKey: String, isDeload: Bool = false) {
        self.id = id
        self.date = date
        self.dayKey = dayKey
        self.isDeload = isDeload
    }
}

/// One plan item within a session.
@Model
public final class ExerciseLog {
    public var session: WorkoutSession?
    public var exerciseId: String
    /// Position in the order items were started within the session.
    public var order: Int
    /// Set when the item is finished or skipped.
    public var completedAt: Date?
    /// Skipped from Today without logging.
    public var skipped: Bool = false
    /// Swapped in for today: the plan's exercise this one stands in for ("machine-chest-press"). nil: it is the
    /// plan's own exercise.
    public var slotExerciseId: String?

    @Relationship(deleteRule: .cascade, inverse: \SetLog.log)
    public var sets: [SetLog] = []

    public init(exerciseId: String, order: Int) {
        self.exerciseId = exerciseId
        self.order = order
    }
}

/// One performed set.
@Model
public final class SetLog {
    public var log: ExerciseLog?
    /// 1-based, in the order performed.
    public var index: Int
    /// kg; 0 for unloaded sets.
    public var weight: Double
    public var reps: Int
    /// Timed sets only.
    public var seconds: Int?
    public var timestamp: Date
    /// A lighter set before the first working set. Never counted: not in the set count, history, progression
    /// or charts; only the CSV lists it.
    public var isRampUp: Bool = false

    public init(index: Int, weight: Double, reps: Int, seconds: Int? = nil, timestamp: Date = .now,
                isRampUp: Bool = false) {
        self.index = index
        self.weight = weight
        self.reps = reps
        self.seconds = seconds
        self.timestamp = timestamp
        self.isRampUp = isRampUp
    }
}

/// Per-exercise overrides edited on the iPhone. nil fields fall back to plan.json.
@Model
public final class ExerciseSettings {
    @Attribute(.unique) public var exerciseId: String
    /// A new name for the exercise, everywhere it appears.
    public var name: String?
    public var increment: Double?
    public var repMin: Int?
    public var repMax: Int?
    public var sets: Int?
    public var restSec: Int?
    public var startWeight: Double?

    public init(exerciseId: String) {
        self.exerciseId = exerciseId
    }
}

/// One body measurement, about every two weeks: weight in kg and nine tape measurements in inches, every one
/// optional (a point left blank stays blank). iPhone only.
@Model
public final class BodyMeasurement {
    @Attribute(.unique) public var id: UUID
    public var date: Date
    /// Kilograms.
    public var weight: Double?
    public var neck: Double?
    public var shoulders: Double?
    public var chest: Double?
    /// Flexed upper arm, at its widest.
    public var arm: Double?
    public var forearm: Double?
    /// At the navel, relaxed.
    public var waist: Double?
    public var hips: Double?
    public var thigh: Double?
    public var calf: Double?

    public init(id: UUID = UUID(), date: Date = .now, weight: Double? = nil, neck: Double? = nil,
                shoulders: Double? = nil, chest: Double? = nil, arm: Double? = nil, forearm: Double? = nil,
                waist: Double? = nil, hips: Double? = nil, thigh: Double? = nil, calf: Double? = nil) {
        self.id = id
        self.date = date
        self.weight = weight
        self.neck = neck
        self.shoulders = shoulders
        self.chest = chest
        self.arm = arm
        self.forearm = forearm
        self.waist = waist
        self.hips = hips
        self.thigh = thigh
        self.calf = calf
    }
}

/// The user's `PlanEdits` (exercises added, removed or moved, and their own exercises), JSON-encoded in one row.
@Model
public final class PlanEditsRecord {
    public var data: Data

    public init(data: Data) {
        self.data = data
    }
}

// MARK: - Derived values

/// Where a plan item stands today.
public enum ItemStatus: Hashable, Sendable {
    case pending
    case inProgress(setsDone: Int)
    case done(Date)
    case skipped(Date)

    public var isFinished: Bool { finishedAt != nil }

    public var finishedAt: Date? {
        switch self {
        case .done(let at), .skipped(let at): at
        case .pending, .inProgress: nil
        }
    }
}

extension WorkoutSession {
    /// The day's gym workout, as every session was before packs.
    public var isMain: Bool { packId == nil }

    public var kind: Pack.Kind { packKind.flatMap(Pack.Kind.init(rawValue:)) ?? .strength }

    public var cardioActivity: CardioActivity? {
        kind == .cardio ? activity.flatMap(CardioActivity.init(rawValue:)) : nil
    }

    /// The interval pack as this session did it.
    public var intervalPack: Pack? {
        packData.flatMap { try? JSONDecoder().decode(Pack.self, from: $0) }
    }

    /// Stamps the session with the pack it is a session of. The gym workout leaves it as it is.
    public func assign(_ pack: Pack) {
        guard !pack.isMain else { return }
        packId = pack.id
        packKind = pack.kind.rawValue
        packName = pack.name
        activity = pack.sessionActivity
        packData = pack.kind == .intervals ? try? JSONEncoder().encode(pack) : nil
    }

    /// The Health workouts SpotMe saved for this session, oldest first.
    public var savedWorkoutIds: [UUID] {
        var ids = (savedWorkoutIdList ?? "").split(separator: ",").compactMap { UUID(uuidString: String($0)) }
        if let latest = healthKitWorkoutId, !ids.contains(latest) { ids.append(latest) }
        return ids
    }

    /// Adds one part of the session (a Finish; Start again makes another) to its time, energy and average heart
    /// rate. The average is weighted by time.
    public func addPart(seconds: TimeInterval, energy: Double?, averageHeartRate average: Double?) {
        let before = activeSeconds ?? 0
        activeSeconds = before + seconds
        if let energy { energyKcal = (energyKcal ?? 0) + energy }
        if let average {
            if let current = averageHeartRate, before + seconds > 0 {
                averageHeartRate = (current * before + average * seconds) / (before + seconds)
            } else {
                averageHeartRate = average
            }
        }
    }

    /// Notes a Health workout saved for this session; it becomes the latest.
    public func saveWorkout(_ id: UUID) {
        var ids = savedWorkoutIds.filter { $0 != id }
        ids.append(id)
        savedWorkoutIdList = ids.map(\.uuidString).joined(separator: ",")
        healthKitWorkoutId = id
    }

    public func log(for exerciseId: String) -> ExerciseLog? {
        logs.first { $0.exerciseId == exerciseId }
    }

    /// Status of every item that has a log in this session, keyed by exerciseId.
    public var statuses: [String: ItemStatus] {
        Dictionary(logs.map { ($0.exerciseId, $0.status) }, uniquingKeysWith: { first, _ in first })
    }

    /// Sets logged in the session, ramp-ups left out.
    public var countedSetCount: Int {
        logs.reduce(0) { $0 + $1.countedSets.count }
    }
}

extension ExerciseLog {
    /// Every set in the order performed, ramp-ups included (the CSV lists them all). Anything that counts sets
    /// uses `orderedCountedSets`.
    public var orderedSets: [SetLog] {
        sets.sorted { $0.index < $1.index }
    }

    /// The sets that count: everything but ramp-ups.
    public var countedSets: [SetLog] {
        sets.filter { !$0.isRampUp }
    }

    /// The sets that count, in the order performed.
    public var orderedCountedSets: [SetLog] {
        orderedSets.filter { !$0.isRampUp }
    }

    /// The counted sets as the engine sees them, in the order performed.
    public var countedLoggedSets: [LoggedSet] {
        orderedCountedSets.map(\.loggedSet)
    }

    /// Ramp-ups alone don't start an item: it stays pending until a working set is logged.
    public var status: ItemStatus {
        if let at = completedAt { return skipped ? .skipped(at) : .done(at) }
        let done = countedSets.count
        return done == 0 ? .pending : .inProgress(setsDone: done)
    }
}

extension SetLog {
    /// The set as the engine sees it. Timed sets carry their seconds in `reps`.
    public var loggedSet: LoggedSet {
        LoggedSet(weight: weight, reps: seconds ?? reps)
    }
}
