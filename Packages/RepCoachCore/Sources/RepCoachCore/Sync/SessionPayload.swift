import Foundation
import SwiftData

/// A session as the watch sends it to the phone (WatchConnectivity `transferUserInfo`).
public struct SessionPayload: Codable, Equatable, Sendable {
    public struct Log: Codable, Equatable, Sendable {
        public var exerciseId: String
        public var order: Int
        public var completedAt: Date?
        public var skipped: Bool
        /// The plan's exercise this one was swapped in for today; nil for the plan's own.
        public var slotExerciseId: String?
        public var sets: [SetEntry]
    }

    public struct SetEntry: Codable, Equatable, Sendable {
        public var index: Int
        public var weight: Double
        public var reps: Int
        public var seconds: Int?
        public var timestamp: Date
        /// A lighter set before the first working set; it travels so the phone keeps it out of the counts.
        public var isRampUp: Bool

        public init(index: Int, weight: Double, reps: Int, seconds: Int? = nil, timestamp: Date,
                    isRampUp: Bool = false) {
            self.index = index
            self.weight = weight
            self.reps = reps
            self.seconds = seconds
            self.timestamp = timestamp
            self.isRampUp = isRampUp
        }

        /// Sets sent before ramp-ups existed are working sets.
        public init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            index = try container.decode(Int.self, forKey: .index)
            weight = try container.decode(Double.self, forKey: .weight)
            reps = try container.decode(Int.self, forKey: .reps)
            seconds = try container.decodeIfPresent(Int.self, forKey: .seconds)
            timestamp = try container.decode(Date.self, forKey: .timestamp)
            isRampUp = try container.decodeIfPresent(Bool.self, forKey: .isRampUp) ?? false
        }
    }

    public var id: UUID
    public var date: Date
    public var dayKey: String
    public var isDeload: Bool
    public var endedAt: Date?
    public var healthKitWorkoutId: UUID?
    /// How hard the workout was, 1 to 10; nil when not given (and in payloads sent before it existed).
    public var effort: Int?
    /// The Health workout(s)' time and energy; nil in payloads sent before they were kept.
    public var activeSeconds: Double?
    public var energyKcal: Double?
    public var averageHeartRate: Double?
    /// The pack the session is of; all nil for the gym workout (and in payloads sent before packs).
    public var packId: String?
    public var packKind: String?
    public var packName: String?
    public var activity: String?
    public var distanceMeters: Double?
    public var floors: Int?
    public var roundsDone: Int?
    public var packData: Data?
    public var logs: [Log]

    /// A snapshot of `session` and everything logged in it.
    public init(_ session: WorkoutSession) {
        id = session.id
        date = session.date
        dayKey = session.dayKey
        isDeload = session.isDeload
        endedAt = session.endedAt
        healthKitWorkoutId = session.healthKitWorkoutId
        effort = session.effort
        activeSeconds = session.activeSeconds
        energyKcal = session.energyKcal
        averageHeartRate = session.averageHeartRate
        packId = session.packId
        packKind = session.packKind
        packName = session.packName
        activity = session.activity
        distanceMeters = session.distanceMeters
        floors = session.floors
        roundsDone = session.roundsDone
        packData = session.packData
        logs = session.logs.sorted { $0.order < $1.order }.map { log in
            Log(exerciseId: log.exerciseId, order: log.order, completedAt: log.completedAt, skipped: log.skipped,
                slotExerciseId: log.slotExerciseId,
                sets: log.orderedSets.map {
                    SetEntry(index: $0.index, weight: $0.weight, reps: $0.reps, seconds: $0.seconds,
                             timestamp: $0.timestamp, isRampUp: $0.isRampUp)
                })
        }
    }

    // MARK: WatchConnectivity

    static let key = "session"

    public var userInfo: [String: Any] {
        guard let data = try? JSONEncoder().encode(self) else { return [:] }
        return [Self.key: data]
    }

    public init?(userInfo: [String: Any]) {
        guard let data = userInfo[Self.key] as? Data,
              let payload = try? JSONDecoder().decode(Self.self, from: data) else { return nil }
        self = payload
    }

    // MARK: Storing

    /// Stores the session only if this device doesn't have it, so a copy restored from the other device never
    /// overwrites what's here. Returns whether it was stored.
    @discardableResult
    public func insertIfMissing(into context: ModelContext) throws -> Bool {
        let id = id
        guard try context.fetchCount(FetchDescriptor<WorkoutSession>(predicate: #Predicate { $0.id == id })) == 0
        else { return false }
        try upsert(into: context)
        return true
    }

    /// Inserts the session, or replaces the stored copy with the same id, so re-sends never duplicate anything.
    @discardableResult
    public func upsert(into context: ModelContext) throws -> WorkoutSession {
        let id = id
        let session: WorkoutSession
        if let existing = try context.fetch(FetchDescriptor<WorkoutSession>(predicate: #Predicate { $0.id == id })).first {
            session = existing
            let old = session.logs
            session.logs.removeAll()
            old.forEach(context.delete)
        } else {
            session = WorkoutSession(id: id, date: date, dayKey: dayKey, isDeload: isDeload)
            context.insert(session)
        }
        session.date = date
        session.dayKey = dayKey
        session.isDeload = isDeload
        session.endedAt = endedAt
        session.healthKitWorkoutId = healthKitWorkoutId
        session.effort = effort
        session.activeSeconds = activeSeconds
        session.energyKcal = energyKcal
        session.averageHeartRate = averageHeartRate
        session.packId = packId
        session.packKind = packKind
        session.packName = packName
        session.activity = activity
        session.distanceMeters = distanceMeters
        session.floors = floors
        session.roundsDone = roundsDone
        session.packData = packData

        for entry in logs {
            insert(entry, order: entry.order, into: session, context: context)
        }
        // A session from a device still on plan 11's weekday keys is stored under the workout it was done in.
        if let plan = try? Plan.bundled() { PlanKeyMigration.relocate(session, plan: plan) }
        try context.save()
        return session
    }

    /// Folds this session's items into `local`, the watch's own session for the same day, keeping the watch's
    /// log for any item both have. For a restored copy of a day the watch had already started again.
    public func merge(into local: WorkoutSession, context: ModelContext) throws {
        let kept = Set(local.logs.map(\.exerciseId))
        var order = (local.logs.map(\.order).max() ?? -1) + 1
        for entry in logs.sorted(by: { $0.order < $1.order })
        where !kept.contains(ExerciseIdRenames.current(entry.exerciseId)) {
            insert(entry, order: order, into: local, context: context)
            order += 1
        }
        try context.save()
    }

    private func insert(_ entry: Log, order: Int, into session: WorkoutSession, context: ModelContext) {
        // A session from a device that still has an old id (a watch not updated yet, a reinstall) is stored
        // under the current one.
        let log = ExerciseLog(exerciseId: ExerciseIdRenames.current(entry.exerciseId), order: order)
        context.insert(log)
        log.session = session
        log.completedAt = entry.completedAt
        log.skipped = entry.skipped
        log.slotExerciseId = entry.slotExerciseId.map(ExerciseIdRenames.current)
        for set in entry.sets {
            let row = SetLog(index: set.index, weight: set.weight, reps: set.reps, seconds: set.seconds,
                             timestamp: set.timestamp, isRampUp: set.isRampUp)
            context.insert(row)
            row.log = log
        }
    }
}
