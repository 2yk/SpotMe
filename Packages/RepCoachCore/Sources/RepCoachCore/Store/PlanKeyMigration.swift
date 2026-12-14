import Foundation
import SwiftData

/// Brings what was stored on an earlier plan in line with the one that ships.
///
/// - **Sessions** logged on plan 11 (before 13 Oct 2026) sit under the weekday keys workouts had then: key "friday"
///   was Push B and is "saturday" from plan 12, and "sunday" is Full Rest. They are told apart by what was logged
///   in them, so this is safe to run any number of times and on a session that arrives from the other device.
/// - **Plan edits** carry the plan version they were made on (`PlanEdits.planKeys`). Changes to days made on an
///   earlier plan describe workouts that are gone, so they are cleared once; the user's exercises and packs stay,
///   and so do the workouts they put on a day (from plan 13 on, the first plan with workouts of a day).
public enum PlanKeyMigration {
    public struct Report: Equatable, Sendable {
        /// Sessions given the key of the workout they were done in.
        public var sessions = 0
        /// Changed days (exercise lists or workouts of a day) cleared because a new plan replaced them.
        public var daysCleared = 0
        /// The Rearrange days mapping was reset to the plan's own.
        public var scheduleReset = false

        public init() {}

        public var isEmpty: Bool { sessions == 0 && daysCleared == 0 && !scheduleReset }

        /// "2 sessions moved, 3 changed days cleared, Rearrange days reset"
        public var summary: String {
            var parts: [String] = []
            if sessions > 0 { parts.append("\(sessions) session\(sessions == 1 ? "" : "s") moved") }
            if daysCleared > 0 { parts.append("\(daysCleared) changed day\(daysCleared == 1 ? "" : "s") cleared") }
            if scheduleReset { parts.append("Rearrange days reset") }
            return parts.joined(separator: ", ")
        }
    }

    /// Where a workout went: sessions under `from` that belong to the workout now at `to`.
    static let moves: [(from: String, to: String)] = [("friday", "saturday"), ("saturday", "sunday")]

    /// Sessions from this day on can't be plan 11's: both devices have had plan 12 since 13 Oct.
    static let lastPlan11Day = DateComponents(calendar: Calendar(identifier: .gregorian),
                                              year: 2026, month: 11, day: 1).date!

    @discardableResult
    public static func run(in context: ModelContext) throws -> Report {
        var report = Report()
        report.sessions = try moveSessions(in: context)
        try migrateEdits(in: context, report: &report)
        if !report.isEmpty { try context.save() }
        return report
    }

    // MARK: Sessions

    /// Whether `session`, kept under `from`, belongs to the workout at `to`: it holds an exercise of that
    /// workout and none of its own.
    static func belongs(_ ids: Set<String>, from: String, to: String, plan: Plan) -> Bool {
        guard let own = plan.days.first(where: { $0.key == from }),
              let target = plan.days.first(where: { $0.key == to }) else { return false }
        return ids.isDisjoint(with: own.items.map(\.exerciseId)) && !ids.isDisjoint(with: target.items.map(\.exerciseId))
    }

    /// The plan's exercise each log of `session` stands in for, under its current id.
    static func loggedIds(_ session: WorkoutSession) -> Set<String> {
        Set(session.logs.map { ExerciseIdRenames.current($0.slotExerciseId ?? $0.exerciseId) })
    }

    /// Gives `session` the key of the workout it was done in. Returns whether it moved.
    @discardableResult
    public static func relocate(_ session: WorkoutSession) -> Bool {
        // A pack's session is kept under the day it was done on, whatever its exercises are.
        guard session.isMain, session.date < lastPlan11Day, let plan = Plan.previousGym,
              let move = moves.first(where: { $0.from == session.dayKey }),
              belongs(loggedIds(session), from: move.from, to: move.to, plan: plan) else { return false }
        session.dayKey = move.to
        return true
    }

    /// Moves sessions to the key of the workout they were done in. Returns how many.
    @discardableResult
    public static func moveSessions(in context: ModelContext) throws -> Int {
        var moved = 0
        for move in moves {
            let from = move.from
            let sessions = try context.fetch(FetchDescriptor<WorkoutSession>(predicate: #Predicate { $0.dayKey == from }))
            for session in sessions where relocate(session) { moved += 1 }
        }
        return moved
    }

    /// Plan 11's Sunday as History names it: its sessions keep the key "sunday", which is Full Rest now.
    /// nil for any other session.
    public static func retiredHeadline(of session: WorkoutSession, in plan: Plan) -> String? {
        guard session.isMain, session.dayKey == "sunday", !session.logs.isEmpty,
              let sunday = plan.days.first(where: { $0.key == "sunday" }),
              loggedIds(session).isDisjoint(with: sunday.items.map(\.exerciseId)) else { return nil }
        return "Long Run + Mobility + Core B"
    }

    // MARK: Plan edits

    private static func migrateEdits(in context: ModelContext, report: inout Report) throws {
        for row in try context.fetch(FetchDescriptor<PlanEditsRecord>()) {
            guard let edits = try? JSONDecoder().decode(PlanEdits.self, from: row.data),
                  edits.planKeys < PlanEdits.currentPlanKeys else { continue }
            let migrated = edits.onCurrentPlanKeys(report: &report)
            if let data = try? JSONEncoder().encode(migrated) { row.data = data }
        }
    }
}

extension PlanEdits {
    /// These edits on the current plan; edits already on it come back as they are. Edits that came from the other
    /// device on an earlier plan are cleared the same way.
    public func onCurrentPlanKeys() -> PlanEdits {
        var report = PlanKeyMigration.Report()
        return onCurrentPlanKeys(report: &report)
    }

    func onCurrentPlanKeys(report: inout PlanKeyMigration.Report) -> PlanEdits {
        guard planKeys < Self.currentPlanKeys else { return self }
        var next = self
        next.planKeys = Self.currentPlanKeys
        next.days = [:]
        next.dayPacks = planKeys >= 13 ? Self.carried(dayPacks) : [:]
        next.schedule = [:]
        report.daysCleared += Set(days.keys).union(dayPacks.keys.filter { next.dayPacks[$0] == nil }).count
        report.scheduleReset = report.scheduleReset || !schedule.isEmpty
        return next
    }

    /// Plan 13's days with workouts of the user's own choosing, on the bundled plan: what they added stays, ahead
    /// of the gym workout or after the day's own as they had it, and the rest of the day is the new plan's. A day
    /// they only took from or reordered follows the new plan.
    private static func carried(_ dayPacks: [String: [String]]) -> [String: [String]] {
        guard let old = try? Plan.previousDaily().planPacks(), let new = try? Plan.bundled().planPacks() else {
            return [:]
        }
        var carried: [String: [String]] = [:]
        for (day, ids) in dayPacks {
            let planned = new.ids(on: day)
            let added = ids.filter { !old.ids(on: day).contains($0) && !planned.contains($0) }
            guard !added.isEmpty else { continue }
            let ahead = ids.prefix { $0 != Pack.mainId }.filter(added.contains)
            carried[day] = ahead + planned + added.filter { !ahead.contains($0) }
        }
        return carried
    }
}
