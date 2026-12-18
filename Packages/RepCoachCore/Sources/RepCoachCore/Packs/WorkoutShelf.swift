import Foundation

/// Every workout there is to start, whatever the day, by kind of training: "All workouts" on the watch, and the
/// Packs tab on the iPhone.
public struct WorkoutShelf: Equatable, Identifiable, Sendable {
    public enum Category: String, CaseIterable, Sendable, Codable {
        case weights, splits, muscles, fullBody, calisthenics, runs, circuits, cardio, recovery

        public var title: String {
            switch self {
            case .weights: "Weights"
            case .splits: "Push Pull Legs"
            case .muscles: "By muscle"
            case .fullBody: "Full body"
            case .calisthenics: "Calisthenics"
            case .runs: "Runs & walks"
            case .circuits: "HIIT & core"
            case .cardio: "Cardio"
            case .recovery: "Recovery"
            }
        }

        /// The categories a workout of this kind can be listed under.
        public static func choices(for kind: Pack.Kind) -> [Category] {
            switch kind {
            case .strength: [.weights, .splits, .muscles, .fullBody, .calisthenics, .recovery]
            case .cardio: [.runs, .cardio]
            case .intervals: [.circuits]
            }
        }

        /// The SF Symbol on its row.
        public var symbol: String {
            switch self {
            case .weights: "dumbbell.fill"
            case .splits: "figure.strengthtraining.traditional"
            case .muscles: "figure.arms.open"
            case .fullBody: "figure.cross.training"
            case .calisthenics: "figure.strengthtraining.functional"
            case .runs: "figure.run"
            case .circuits: "bolt.fill"
            case .cardio: "figure.elliptical"
            case .recovery: "figure.cooldown"
            }
        }
    }

    /// One workout on a shelf.
    public struct Entry: Equatable, Identifiable, Sendable {
        public var pack: Pack
        /// The shelf it is on.
        public var category: Category
        /// Names it for good, whatever the day: "day.tuesday", "run.thursday", "ready-push", the user's "pack-…".
        /// `pack.id` is what a session of it is stored under, and says "main" or "run" on the day it belongs to.
        /// A copy the user made of a workout takes its place and keeps its library id.
        public var libraryId: String
        /// The workout of the plan, the ready-made ones or the quick starts that the user's copy stands in for.
        public var replaces: Pack?
        public var id: String { libraryId }
        /// The plan's, a ready-made one or a quick start, even if the user changed it; false for one the user made.
        public var isBuiltIn: Bool

        init(pack: Pack, category: Category, libraryId: String, isBuiltIn: Bool = true) {
            self.pack = pack
            self.category = category
            self.libraryId = libraryId
            self.isBuiltIn = isBuiltIn
        }
    }

    public var category: Category
    public var entries: [Entry]
    public var id: Category { category }

    /// The workouts, in order.
    public var packs: [Pack] { entries.map(\.pack) }
}

extension PlanDay {
    /// What the day's list is called in All workouts. "Weights A" says nothing about the workout, so the plan's
    /// weights go by what they train; "Legs" alone is the Push Pull Legs one, and the plan's also works the glutes.
    public var listName: String {
        let parts = focus.components(separatedBy: " · ")
        guard parts[0].hasPrefix("Weights"), parts.count > 1 else { return parts[0] }
        let trains = parts.dropFirst().joined(separator: " · ")
        return trains == "Legs" ? "Legs & Glutes" : trains
    }
}

extension Pack {
    /// A day's list of exercises, started on another day.
    public static func planListId(_ dayKey: String) -> String { "day.\(dayKey)" }

    /// Another day's run, apart from the day's own.
    static func runId(of dayKey: String) -> String { "\(runId).\(dayKey)" }

    /// Where it is listed: the category the user chose, else by its kind and name.
    public var shelf: WorkoutShelf.Category {
        if let category { return category }
        switch kind {
        case .cardio:
            return activity.map { $0.isRun || $0.isWalk } == true ? .runs : .cardio
        case .intervals:
            return .circuits
        case .strength:
            if name.localizedCaseInsensitiveContains("calisthenics") { return .calisthenics }
            if name.localizedCaseInsensitiveContains("recovery") { return .recovery }
            return .weights
        }
    }
}

extension PlanEdits {
    /// The list of exercises `id` names when it is another day's or a ready-made one; nil for any other id. `plan` is
    /// the plan as the user has it, without its runs.
    public func namedList(_ id: String, plan: Plan, planned: PlanPacks) -> Pack? {
        if let ready = ReadyWorkout.all(plan: plan).first(where: { $0.pack.id == id }) { return ready.pack }
        return plan.days.first { Pack.planListId($0.key) == id }.flatMap { dayList($0, planned: planned) }
    }

    private func dayList(_ day: PlanDay, planned: PlanPacks) -> Pack? {
        let items = combined(day, planned: planned).items
        guard !items.isEmpty else { return nil }
        return Pack(id: Pack.planListId(day.key), name: day.listName, kind: .strength, items: items)
    }

    /// Every workout, by category: each plan day's list, runs and circuits, the ready-made workouts and circuits,
    /// the user's own packs and a quick start of each cardio. On `dayKey` the day's own keep their ids, so that
    /// doing one from here counts for the day; with no day (""), every list and run has the id of its own day.
    /// A list renamed from the plan's carries the plan's name as its note. Workouts the user took out are left out.
    public func shelves(plan: Plan, planned: PlanPacks, on dayKey: String) -> [WorkoutShelf] {
        shelves(of: library(plan: plan, planned: planned, on: dayKey).filter { !hidden.contains($0.libraryId) })
    }

    /// Takes a workout out of All workouts and Packs. One of the user's own is deleted, and comes off its days; one of
    /// the plan's, a ready-made one or a quick start is only put away, with the user's version of it, so the plan's
    /// days keep theirs. `removedWorkouts` lists them to put back.
    public mutating func removeWorkout(_ entry: WorkoutShelf.Entry) {
        if entry.isBuiltIn {
            hidden.insert(entry.libraryId)
        } else {
            deletePack(entry.pack.id)
        }
    }

    public mutating func restoreWorkout(_ libraryId: String) {
        hidden.remove(libraryId)
    }

    /// Gives up the user's version of a workout of the plan, a ready-made one or a quick start: the original is back,
    /// on the days the version was on. Only the plan's runs and circuits can be on a day: a ready-made one or a quick
    /// start isn't, so the version just comes off its days.
    public mutating func revertWorkout(_ entry: WorkoutShelf.Entry, planned: PlanPacks) {
        guard entry.replaces != nil, packs[entry.pack.id] != nil else { return }
        let copy = entry.pack.id
        let isRun = entry.libraryId.hasPrefix("run.")
        let runDay = isRun ? String(entry.libraryId.dropFirst("run.".count)) : nil
        let originalId = isRun ? Pack.runId : entry.libraryId
        for (key, ids) in dayPacks where ids.contains(copy) {
            let original = (runDay == nil || runDay == key) && planned.pack(originalId, on: key) != nil
                ? originalId : nil
            var next: [String] = []
            for id in ids {
                let replacement = id == copy ? original : id
                if let replacement, !next.contains(replacement) { next.append(replacement) }
            }
            setPackIds(next, on: key, planned: planned)
        }
        packs[copy] = nil
    }

    /// The workouts the user took out, to put back.
    public func removedWorkouts(plan: Plan, planned: PlanPacks) -> [WorkoutShelf.Entry] {
        library(plan: plan, planned: planned, on: "").filter { hidden.contains($0.libraryId) }
    }

    private func shelves(of found: [WorkoutShelf.Entry]) -> [WorkoutShelf] {
        WorkoutShelf.Category.allCases.compactMap { category in
            let entries = found.filter { $0.category == category }
            return entries.isEmpty ? nil : WorkoutShelf(category: category, entries: entries)
        }
    }

    private func library(plan: Plan, planned: PlanPacks, on dayKey: String) -> [WorkoutShelf.Entry] {
        var found: [WorkoutShelf.Entry] = []
        var ids = Set<String>()
        func add(_ pack: Pack, libraryId: String? = nil, to category: WorkoutShelf.Category? = nil,
                 isBuiltIn: Bool = true) {
            let libraryId = libraryId ?? pack.id
            if ids.insert(libraryId).inserted {
                found.append(WorkoutShelf.Entry(pack: pack, category: category ?? pack.shelf, libraryId: libraryId,
                                                isBuiltIn: isBuiltIn))
            }
        }

        for day in plan.days {
            guard var list = dayList(day, planned: planned) else { continue }
            let libraryId = list.id
            if day.key == dayKey { list.id = Pack.mainId }
            let headline = day.focus.components(separatedBy: " · ")[0]
            if list.name != headline { list.note = headline }
            add(list, libraryId: libraryId)
        }
        for ready in ReadyWorkout.all(plan: plan) { add(ready.pack, to: ready.category) }
        for key in planned.days {
            guard var run = planned.runs[key] else { continue }
            let libraryId = Pack.runId(of: key)
            if key != dayKey { run.id = libraryId }
            add(run, libraryId: libraryId)
        }
        for pack in planned.days.flatMap({ planned.shelf(on: $0) }) { add(pack) }
        // The user's own go here, ahead of the starters and quick starts.
        let ownAt = found.count
        for pack in Pack.starters { add(pack) }
        for activity in CardioActivity.allCases {
            add(Pack(id: "quick-\(activity.rawValue)", name: activity.name, kind: .cardio, activity: activity))
        }

        // The user's copy of one of these takes its place, on the shelf it chose or the same one. A day's list is
        // changed in Plan, so nothing stands in for it. A starter or quick start is only replaced by a copy made
        // of it: a pack of his own called "Elliptical" is his, not the quick start.
        var own: [WorkoutShelf.Entry] = []
        for pack in packs.values.sorted(by: { ($0.name, $0.id) < ($1.name, $1.id) }) {
            func free(_ entry: WorkoutShelf.Entry) -> Bool {
                entry.replaces == nil && packs[entry.pack.id] == nil && !entry.pack.isMain
                    && !entry.libraryId.hasPrefix("day.")
            }
            let named = pack.basedOn.flatMap { id in found.firstIndex { $0.libraryId == id && free($0) } }
            if let at = named ?? found.firstIndex(where: {
                free($0) && !Self.isQuick($0.libraryId) && $0.pack.name == pack.name && $0.pack.kind == pack.kind
            }) {
                found[at].category = pack.category ?? found[at].category
                found[at].replaces = found[at].pack
                found[at].pack = pack
            } else if ids.insert(pack.id).inserted {
                own.append(WorkoutShelf.Entry(pack: pack, category: pack.shelf, libraryId: pack.id, isBuiltIn: false))
            }
        }
        found.insert(contentsOf: own, at: ownAt)
        return found
    }

    /// A starter circuit or a quick start of a cardio activity.
    private static func isQuick(_ libraryId: String) -> Bool {
        libraryId.hasPrefix("starter-") || libraryId.hasPrefix("quick-")
    }
}
