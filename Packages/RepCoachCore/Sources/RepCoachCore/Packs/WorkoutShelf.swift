import Foundation

/// Every workout there is to start, whatever the day, by kind of training: "All workouts" on the watch.
public struct WorkoutShelf: Equatable, Identifiable, Sendable {
    public enum Category: String, CaseIterable, Sendable {
        case weights, calisthenics, runs, circuits, cardio, recovery

        public var title: String {
            switch self {
            case .weights: "Weights"
            case .calisthenics: "Calisthenics"
            case .runs: "Runs & walks"
            case .circuits: "HIIT & core"
            case .cardio: "Cardio"
            case .recovery: "Recovery"
            }
        }
    }

    public var category: Category
    /// The plan's first, then the user's own, then the ready-made ones.
    public var packs: [Pack]
    public var id: Category { category }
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
    /// The list of exercises of the plan day that `id` names, as a pack; nil for any other id. `plan` is the plan as
    /// the user has it, without its runs.
    public func planList(_ id: String, plan: Plan, planned: PlanPacks) -> Pack? {
        guard let day = plan.days.first(where: { Pack.planListId($0.key) == id }) else { return nil }
        let items = combined(day, planned: planned).items
        guard !items.isEmpty else { return nil }
        return Pack(id: id, name: day.focus.components(separatedBy: " · ")[0], kind: .strength, items: items)
    }

    /// Every workout, by category: each plan day's list, runs and circuits, the user's own packs, the ready-made
    /// circuits and a quick start of each cardio. On `dayKey` the day's own keep their ids, so that doing one from
    /// here counts for the day.
    public func shelves(plan: Plan, planned: PlanPacks, on dayKey: String) -> [WorkoutShelf] {
        var found: [Pack] = []
        var ids = Set<String>()
        func add(_ pack: Pack) {
            if ids.insert(pack.id).inserted { found.append(pack) }
        }

        for day in plan.days {
            guard var list = planList(Pack.planListId(day.key), plan: plan, planned: planned) else { continue }
            if day.key == dayKey { list.id = Pack.mainId }
            add(list)
        }
        for key in planned.days {
            guard var run = planned.runs[key] else { continue }
            if key != dayKey { run.id = Pack.runId(of: key) }
            add(run)
        }
        for pack in planned.days.flatMap({ planned.shelf(on: $0) }) { add(pack) }

        // The user's copy of one of the plan's takes its place.
        let own = packs.values.sorted { $0.name < $1.name }
        for pack in own {
            found.removeAll { $0.name == pack.name && $0.kind == pack.kind && !$0.isMain }
            add(pack)
        }
        for pack in Pack.starters { add(pack) }
        for activity in CardioActivity.allCases {
            add(Pack(id: "quick-\(activity.rawValue)", name: activity.name, kind: .cardio, activity: activity))
        }

        return WorkoutShelf.Category.allCases.compactMap { category in
            let packs = found.filter { $0.shelf == category }
            return packs.isEmpty ? nil : WorkoutShelf(category: category, packs: packs)
        }
    }
}
