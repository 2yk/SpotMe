import Foundation
import SwiftData

/// The user's changes to the plan's days: exercises added, removed or moved, exercises they created, and which
/// weekday each workout is on. plan.json never changes; these apply on top of it. Renames and prescriptions are
/// per exercise, in `ExerciseOverrides`.
///
/// A plan day is a workout (its `key`: "monday" is the Pull A workout, whatever weekday it is on) standing on a
/// weekday (`weekday`; `title` is that weekday's name). History, swaps and exercise lists belong to the workout's
/// key; rearranging the days changes only which weekday each workout stands on.
public struct PlanEdits: Codable, Hashable, Sendable {
    /// By dayKey: the day's exerciseIds in order, for the days the user changed.
    public var days: [String: [String]]
    /// Exercises the user created, by exerciseId.
    public var custom: [String: PlanItem]
    /// The workout on each weekday (1 = Sunday … 7 = Saturday, as `PlanDay.weekday`) where it isn't the plan's:
    /// weekday → workout key. A weekday not listed has the workout the plan puts there. The listed and unlisted
    /// workouts must still fill the seven weekdays once each; anything else is ignored.
    public var schedule: [Int: String]
    /// The plan version `days`, `dayPacks` and `schedule` were made on. Plan 13 replaced every day's workout, so
    /// changes to days saved before it (no value here: version 11) are cleared by `PlanKeyMigration`. The user's
    /// exercises and packs stay.
    public var planKeys: Int
    /// The user's own packs (cardio, intervals, their own strength lists), by id.
    public var packs: [String: Pack]
    /// By dayKey: the day's pack ids in order, for the days whose packs the user changed.
    public var dayPacks: [String: [String]]
    /// Workouts the user took out of All workouts and Packs, by library id (`WorkoutShelf.Entry.libraryId`): the
    /// plan's, the ready-made and the quick ones. A plan workout stays on its day.
    public var hidden: Set<String>

    /// The plan version new edits are made on.
    public static let currentPlanKeys = 14

    public init(days: [String: [String]] = [:], custom: [String: PlanItem] = [:], schedule: [Int: String] = [:],
                packs: [String: Pack] = [:], dayPacks: [String: [String]] = [:], hidden: Set<String> = []) {
        self.days = days
        self.custom = custom
        self.schedule = schedule
        self.packs = packs
        self.dayPacks = dayPacks
        self.hidden = hidden
        planKeys = Self.currentPlanKeys
    }

    /// Edits saved before the weekdays could be rearranged have no schedule; edits saved before plan 12 have no
    /// `planKeys`.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        days = try container.decodeIfPresent([String: [String]].self, forKey: .days) ?? [:]
        custom = try container.decodeIfPresent([String: PlanItem].self, forKey: .custom) ?? [:]
        schedule = try container.decodeIfPresent([Int: String].self, forKey: .schedule) ?? [:]
        planKeys = try container.decodeIfPresent(Int.self, forKey: .planKeys) ?? 11
        packs = try container.decodeIfPresent([String: Pack].self, forKey: .packs) ?? [:]
        dayPacks = try container.decodeIfPresent([String: [String]].self, forKey: .dayPacks) ?? [:]
        hidden = try container.decodeIfPresent(Set<String>.self, forKey: .hidden) ?? []
    }

    public var isEmpty: Bool {
        days.isEmpty && custom.isEmpty && schedule.isEmpty && packs.isEmpty && dayPacks.isEmpty && hidden.isEmpty
    }

    /// `plan` as the user has it: the days' lists changed (an exercise from another day comes with that day's
    /// prescription; ids that no longer exist are left out) and the workouts on their weekdays.
    public func applied(to plan: Plan) -> Plan {
        scheduled(itemsApplied(to: plan))
    }

    private func itemsApplied(to plan: Plan) -> Plan {
        guard !days.isEmpty else { return plan }
        let catalog = Self.catalog(plan: plan, custom: custom)
        var result = plan
        for index in result.days.indices {
            let day = result.days[index]
            guard let ids = days[day.key] else { continue }
            let own = Dictionary(day.items.map { ($0.exerciseId, $0) }, uniquingKeysWith: { first, _ in first })
            result.days[index].items = ids.compactMap { own[$0] ?? catalog[$0] }
        }
        return result
    }

    /// Every exercise there is, one per exerciseId: the plan's in plan order, then the user's own.
    public func library(plan: Plan) -> [PlanItem] {
        var seen = Set<String>()
        var items = plan.days.flatMap(\.items).filter { seen.insert($0.exerciseId).inserted }
        items += custom.values.sorted { $0.name < $1.name }.filter { seen.insert($0.exerciseId).inserted }
        return items
    }

    // MARK: Changing a day

    /// `day`'s exerciseIds as they stand. `day` is the plan's own, before edits.
    public func itemIds(for day: PlanDay) -> [String] {
        days[day.key] ?? day.items.map(\.exerciseId)
    }

    public mutating func remove(_ exerciseId: String, from day: PlanDay) {
        setItemIds(itemIds(for: day).filter { $0 != exerciseId }, for: day)
    }

    /// Moves by offsets in the day as shown (`applied(to:)`), which leaves out ids that no longer exist.
    public mutating func move(from source: IndexSet, to destination: Int, in day: PlanDay, plan: Plan) {
        var ids = liveItemIds(for: day, plan: plan)
        let moving = source.sorted().map { ids[$0] }
        let before = source.filter { $0 < destination }.count
        for index in source.sorted(by: >) { ids.remove(at: index) }
        ids.insert(contentsOf: moving, at: destination - before)
        setItemIds(ids, for: day)
    }

    /// Adds `item` to `day`, keeping its definition if it's one the user created. It goes after the day's last
    /// exercise, ahead of a trailing cooldown, unless `index` says where. Already there: nothing changes.
    public mutating func add(_ item: PlanItem, to day: PlanDay, at index: Int? = nil, plan: Plan) {
        var ids = liveItemIds(for: day, plan: plan)
        guard !ids.contains(item.exerciseId) else { return }
        if Self.catalog(plan: plan, custom: [:])[item.exerciseId] == nil {
            custom[item.exerciseId] = item
        }
        let catalog = Self.catalog(plan: plan, custom: custom)
        let own = Dictionary(day.items.map { ($0.exerciseId, $0) }, uniquingKeysWith: { first, _ in first })
        let lastExercise = ids.lastIndex { id in (own[id] ?? catalog[id]).map { $0.kind != .checklist } ?? false }
        let position = index ?? lastExercise.map { $0 + 1 } ?? ids.count
        ids.insert(item.exerciseId, at: min(max(position, 0), ids.count))
        setItemIds(ids, for: day)
    }

    /// Back to the plan's own list for `day`, and to its own packs. The user's packs stay saved.
    public mutating func reset(_ day: PlanDay) {
        days[day.key] = nil
        dayPacks[day.key] = nil
    }

    /// Whether `day`'s list or its packs differ from the plan's.
    public func isEdited(_ day: PlanDay) -> Bool {
        days[day.key] != nil || dayPacks[day.key] != nil
    }

    /// `day`'s ids that still resolve to an exercise, in order: the day as shown.
    private func liveItemIds(for day: PlanDay, plan: Plan) -> [String] {
        let catalog = Self.catalog(plan: plan, custom: custom)
        let own = Set(day.items.map(\.exerciseId))
        return itemIds(for: day).filter { own.contains($0) || catalog[$0] != nil }
    }

    /// Makes `ids` the day's list; the plan's own order clears the edit.
    public mutating func setItemIds(_ ids: [String], for day: PlanDay) {
        days[day.key] = ids == day.items.map(\.exerciseId) ? nil : ids
    }

    private static func catalog(plan: Plan, custom: [String: PlanItem]) -> [String: PlanItem] {
        var catalog: [String: PlanItem] = [:]
        for item in plan.days.flatMap(\.items) where catalog[item.exerciseId] == nil {
            catalog[item.exerciseId] = item
        }
        return catalog.merging(custom) { planned, _ in planned }
    }

    // MARK: Creating an exercise

    /// A new exercise's id: "custom-" and its name as a slug, made unique among `taken`.
    public static func newExerciseId(name: String, taken: Set<String>) -> String {
        let slug = String(name.lowercased().map { $0.isLetter || $0.isNumber ? $0 : "-" })
            .split(separator: "-", omittingEmptySubsequences: true)
            .joined(separator: "-")
        let base = "custom-" + (slug.isEmpty ? "exercise" : String(slug.prefix(40)))
        var id = base
        var suffix = 2
        while taken.contains(id) {
            id = "\(base)-\(suffix)"
            suffix += 1
        }
        return id
    }

    // MARK: Storage

    /// The edits stored in `context`, or none.
    public static func load(from context: ModelContext) -> PlanEdits {
        let rows = (try? context.fetch(FetchDescriptor<PlanEditsRecord>())) ?? []
        return rows.first.flatMap { try? JSONDecoder().decode(PlanEdits.self, from: $0.data) } ?? PlanEdits()
    }

    /// Stores these edits in `context`, replacing what was there. No edits, no row.
    public func save(to context: ModelContext) throws {
        let rows = try context.fetch(FetchDescriptor<PlanEditsRecord>())
        if isEmpty {
            rows.forEach(context.delete)
        } else {
            let data = try JSONEncoder().encode(self)
            if let row = rows.first {
                row.data = data
                rows.dropFirst().forEach(context.delete)
            } else {
                context.insert(PlanEditsRecord(data: data))
            }
        }
        try context.save()
    }
}
