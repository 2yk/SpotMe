import Foundation
import SwiftData

/// Writes today's workout. Every change is saved straight away, so a crash or a flat battery loses nothing.
public struct WorkoutRecorder {
    public let context: ModelContext
    public var calendar: Calendar

    public init(context: ModelContext, calendar: Calendar = .current) {
        self.context = context
        self.calendar = calendar
    }

    /// The session for `dayKey` started on the same calendar day as `date`, if any.
    /// - Parameter pack: a strength pack of the user's; nil for the day's gym workout.
    public func session(for dayKey: String, on date: Date = .now, pack: String? = nil) throws -> WorkoutSession? {
        try sessions(for: dayKey, on: date).first { $0.packId == pack }
    }

    /// Every session of `dayKey` started on `date`'s calendar day, oldest first: the gym workout and packs.
    public func sessions(for dayKey: String, on date: Date = .now) throws -> [WorkoutSession] {
        let start = calendar.startOfDay(for: date)
        guard let end = calendar.date(byAdding: .day, value: 1, to: start) else { return [] }
        let key = dayKey
        return try context.fetch(FetchDescriptor<WorkoutSession>(
            predicate: #Predicate { $0.dayKey == key && $0.date >= start && $0.date < end },
            sortBy: [SortDescriptor(\.date)]
        ))
    }

    /// Ids of the packs with a finished session today (`Pack.mainId` for the gym workout).
    public func donePackIds(for dayKey: String, on date: Date = .now) throws -> Set<String> {
        Set(try sessions(for: dayKey, on: date).filter { $0.endedAt != nil }.map { $0.packId ?? Pack.mainId })
    }

    /// Today's session for `dayKey`, started now if there isn't one yet.
    /// - Parameter pack: a strength pack of the user's; nil for the day's gym workout.
    public func startSession(for dayKey: String, on date: Date = .now, isDeload: Bool,
                             pack: Pack? = nil) throws -> WorkoutSession {
        let packId = pack.flatMap { $0.isMain ? nil : $0.id }
        if let existing = try session(for: dayKey, on: date, pack: packId) { return existing }
        let session = WorkoutSession(date: date, dayKey: dayKey, isDeload: isDeload)
        if let pack { session.assign(pack) }
        context.insert(session)
        try context.save()
        return session
    }

    /// A session of a cardio or interval pack. Every start is its own: two runs in a day are two sessions.
    public func startActivity(_ pack: Pack, dayKey: String, on date: Date = .now) throws -> WorkoutSession {
        let session = WorkoutSession(date: date, dayKey: dayKey)
        session.assign(pack)
        context.insert(session)
        try context.save()
        return session
    }

    /// The log for `exerciseId` in `session`, created on first use.
    /// - Parameter slot: for an exercise swapped in for today, the plan's exercise it stands in for.
    public func log(for exerciseId: String, slot: String? = nil, in session: WorkoutSession) throws -> ExerciseLog {
        if let existing = session.log(for: exerciseId) { return existing }
        let log = ExerciseLog(exerciseId: exerciseId, order: session.logs.count)
        log.slotExerciseId = slot
        context.insert(log)
        log.session = session
        try context.save()
        return log
    }

    /// Ramp-up sets take the next index like any other, so the order performed stays one sequence.
    @discardableResult
    public func addSet(to log: ExerciseLog, weight: Double, reps: Int, seconds: Int? = nil,
                       at date: Date = .now, isRampUp: Bool = false) throws -> SetLog {
        let index = (log.sets.map(\.index).max() ?? 0) + 1
        let set = SetLog(index: index, weight: weight, reps: reps, seconds: seconds, timestamp: date,
                         isRampUp: isRampUp)
        context.insert(set)
        set.log = log
        try context.save()
        return set
    }

    /// Removes the most recent set and reopens the item. Returns the removed set, or nil if there was none.
    @discardableResult
    public func removeLastSet(from log: ExerciseLog) throws -> LoggedSet? {
        guard let last = log.sets.max(by: { $0.index < $1.index }) else { return nil }
        let removed = last.loggedSet
        log.sets.removeAll { $0.persistentModelID == last.persistentModelID }
        context.delete(last)
        log.completedAt = nil
        log.skipped = false
        try context.save()
        return removed
    }

    public func complete(_ log: ExerciseLog, at date: Date = .now) throws {
        log.completedAt = date
        log.skipped = false
        try context.save()
    }

    public func skip(_ log: ExerciseLog, at date: Date = .now) throws {
        log.completedAt = date
        log.skipped = true
        try context.save()
    }

    /// Puts a finished or skipped item back on the list. Logged sets are kept.
    public func reopen(_ log: ExerciseLog) throws {
        log.completedAt = nil
        log.skipped = false
        try context.save()
    }

    public func finish(_ session: WorkoutSession, at date: Date = .now) throws {
        session.endedAt = date
        try context.save()
    }

    /// Start again: a finished session is open again. Everything logged stays; finishing again ends it again.
    public func reopen(_ session: WorkoutSession) throws {
        session.endedAt = nil
        try context.save()
    }

    /// Stores how hard the workout was, 1 to 10 (anything else is clamped); nil clears it.
    public func setEffort(_ effort: Int?, on session: WorkoutSession) throws {
        session.effort = effort.map { min(max($0, 1), 10) }
        try context.save()
    }

    /// Sessions from before `date`'s day that were never finished, e.g. when Finish workout wasn't tapped.
    public func unfinishedSessions(before date: Date = .now) throws -> [WorkoutSession] {
        let start = calendar.startOfDay(for: date)
        return try context.fetch(FetchDescriptor<WorkoutSession>(
            predicate: #Predicate { $0.endedAt == nil && $0.date < start },
            sortBy: [SortDescriptor(\.date)]))
    }

    /// Finishes a forgotten session at the last moment anything was logged in it; a run or circuit, which logs no
    /// sets, after the time it had been running.
    public func finishAtLastActivity(_ session: WorkoutSession) throws {
        let moments = session.logs.flatMap { log in [log.completedAt].compactMap { $0 } + log.sets.map(\.timestamp) }
        try finish(session, at: moments.max() ?? session.date.addingTimeInterval(session.activeSeconds ?? 0))
    }

    /// Closes a session that was never finished. A run or circuit cut off within its first minute holds nothing and
    /// is deleted instead. False when it was deleted.
    @discardableResult
    public func closeForgotten(_ session: WorkoutSession) throws -> Bool {
        if session.kind != .strength, (session.activeSeconds ?? 0) < 60 {
            try delete(session)
            return false
        }
        try finishAtLastActivity(session)
        return true
    }

    /// Runs and circuits never finished, today's included.
    public func unfinishedActivities() throws -> [WorkoutSession] {
        try context.fetch(FetchDescriptor<WorkoutSession>(
            predicate: #Predicate { $0.endedAt == nil && $0.packKind != nil },
            sortBy: [SortDescriptor(\.date)]))
            .filter { $0.kind != .strength }
    }

    /// Deletes one exercise's log and what is in it, e.g. ramp-ups logged before the exercise was swapped.
    public func delete(_ log: ExerciseLog) throws {
        context.delete(log)
        try context.save()
    }

    /// Deletes a session and everything logged in it: a discarded workout.
    public func delete(_ session: WorkoutSession) throws {
        context.delete(session)
        try context.save()
    }

    /// Deletes the stored sessions among `ids`. Returns how many there were.
    @discardableResult
    public func deleteSessions(_ ids: some Sequence<UUID>) throws -> Int {
        let wanted = Set(ids)
        guard !wanted.isEmpty else { return 0 }
        let doomed = try context.fetch(FetchDescriptor<WorkoutSession>()).filter { wanted.contains($0.id) }
        doomed.forEach(context.delete)
        try context.save()
        return doomed.count
    }

    /// Stored sessions' ids and start dates, oldest first (from `since` on, if given), for comparing with the
    /// other device.
    public func sessionStamps(since: Date? = nil) throws -> [(id: UUID, date: Date)] {
        let start = since ?? .distantPast
        return try context.fetch(FetchDescriptor<WorkoutSession>(predicate: #Predicate { $0.date >= start },
                                                                 sortBy: [SortDescriptor(\.date)]))
            .map { (id: $0.id, date: $0.date) }
    }

    /// Stored sessions' ids, oldest first.
    public func sessionIds(since: Date? = nil) throws -> [UUID] {
        try sessionStamps(since: since).map(\.id)
    }
}
