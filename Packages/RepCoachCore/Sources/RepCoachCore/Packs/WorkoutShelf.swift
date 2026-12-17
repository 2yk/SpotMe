import Foundation

/// Every workout there is to start, whatever the day, by kind of training: "All workouts" on the watch.
public struct WorkoutShelf: Equatable, Identifiable, Sendable {
    public enum Category: String, CaseIterable, Sendable {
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
    }

    public var category: Category
    /// The plan's and the ready-made ones, then the user's own.
    public var packs: [Pack]
    public var id: Category { category }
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

    fileprivate var shelf: WorkoutShelf.Category {
        switch kind {
        case .cardio: activity.map { $0.isRun || $0.isWalk } == true ? .runs : .cardio
        case .intervals: .circuits
        case .strength:
            if name.localizedCaseInsensitiveContains("calisthenics") { .calisthenics }
            else if name.localizedCaseInsensitiveContains("recovery") { .recovery }
            else { .weights }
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
    /// doing one from here counts for the day. A list renamed from the plan's carries the plan's name as its note.
    public func shelves(plan: Plan, planned: PlanPacks, on dayKey: String) -> [WorkoutShelf] {
        var found: [(category: WorkoutShelf.Category, pack: Pack)] = []
        var ids = Set<String>()
        func add(_ pack: Pack, to category: WorkoutShelf.Category? = nil) {
            if ids.insert(pack.id).inserted { found.append((category ?? pack.shelf, pack)) }
        }

        for day in plan.days {
            guard var list = dayList(day, planned: planned) else { continue }
            if day.key == dayKey { list.id = Pack.mainId }
            let headline = day.focus.components(separatedBy: " · ")[0]
            if list.name != headline { list.note = headline }
            add(list)
        }
        for ready in ReadyWorkout.all(plan: plan) { add(ready.pack, to: ready.category) }
        for key in planned.days {
            guard var run = planned.runs[key] else { continue }
            if key != dayKey { run.id = Pack.runId(of: key) }
            add(run)
        }
        for pack in planned.days.flatMap({ planned.shelf(on: $0) }) { add(pack) }

        // The user's copy of one of these takes its place, on the same shelf.
        for pack in packs.values.sorted(by: { $0.name < $1.name }) {
            if let at = found.firstIndex(where: {
                $0.pack.name == pack.name && $0.pack.kind == pack.kind && !$0.pack.isMain
            }) {
                found[at].pack = pack
            } else {
                add(pack)
            }
        }
        for pack in Pack.starters { add(pack) }
        for activity in CardioActivity.allCases {
            add(Pack(id: "quick-\(activity.rawValue)", name: activity.name, kind: .cardio, activity: activity))
        }

        return WorkoutShelf.Category.allCases.compactMap { category in
            let packs = found.filter { $0.category == category }.map(\.pack)
            return packs.isEmpty ? nil : WorkoutShelf(category: category, packs: packs)
        }
    }
}
