import Foundation

/// The workouts plan.json itself puts on a day beside the gym list: the run ahead of it, anything else behind.
public struct PlanPacks: Equatable, Sendable {
    /// By day key: the plan's run.
    public var runs: [String: Pack]
    /// By day key: the plan's other workouts, in order.
    public var extras: [String: [Pack]]

    public init(runs: [String: Pack] = [:], extras: [String: [Pack]] = [:]) {
        self.runs = runs
        self.extras = extras
    }

    /// The plan's own list of pack ids for a day.
    public func ids(on dayKey: String) -> [String] {
        (runs[dayKey] == nil ? [] : [Pack.runId]) + [Pack.mainId] + (extras[dayKey] ?? []).map(\.id)
    }

    /// The plan's pack `id` on that day.
    public func pack(_ id: String, on dayKey: String) -> Pack? {
        id == Pack.runId ? runs[dayKey] : extras[dayKey]?.first { $0.id == id }
    }
}

extension Plan {
    /// The plan's own packs. `self` is the plan as shipped, runs included.
    public func planPacks() -> PlanPacks {
        PlanPacks(runs: runPacks(),
                  extras: Dictionary(days.compactMap { day in day.packs.map { (day.key, $0) } },
                                     uniquingKeysWith: { first, _ in first }))
    }

    /// The plan's runs as packs, by day key: each "Run · …" item becomes that day's outdoor run, its goal read
    /// from the item's "30 min" or "5 km". `self` is the plan as shipped, runs included.
    public func runPacks() -> [String: Pack] {
        var packs: [String: Pack] = [:]
        for day in days {
            guard let run = day.items.first(where: \.isRun) else { continue }
            packs[day.key] = Pack(id: Pack.runId, name: run.name, kind: .cardio, activity: .outdoorRun,
                                  goalMinutes: Self.minutes(in: run.display),
                                  goalKm: Self.kilometres(in: run.display), note: run.note)
        }
        return packs
    }

    /// "30 min" → 30.
    static func minutes(in text: String?) -> Int? {
        guard let text, text.lowercased().contains("min") else { return nil }
        return Int(text.prefix { $0.isNumber })
    }

    /// "5 km" → 5.
    static func kilometres(in text: String?) -> Double? {
        guard let text, text.lowercased().hasSuffix(" km") else { return nil }
        return Double(text.dropLast(3))
    }
}

/// The user's packs and which of them are on each day.
extension PlanEdits {
    /// The pack ids on a day, in order: the user's list, else the plan's (its run, the gym workout, its other
    /// workouts). The gym workout is always there, and ids that no longer resolve are left out.
    public func packIds(on dayKey: String, planned: PlanPacks) -> [String] {
        var ids = dayPacks[dayKey] ?? planned.ids(on: dayKey)
        ids = ids.filter { $0 == Pack.mainId || planned.pack($0, on: dayKey) != nil || packs[$0] != nil }
        if !ids.contains(Pack.mainId) { ids.append(Pack.mainId) }
        var seen = Set<String>()
        return ids.filter { seen.insert($0).inserted }
    }

    /// The pack `id` as it stands on `day`. The gym workout is named after the day.
    public func pack(_ id: String, on day: PlanDay, planned: PlanPacks) -> Pack? {
        if id == Pack.mainId {
            return Pack(id: Pack.mainId, name: day.focus.components(separatedBy: " · ")[0], kind: .strength)
        }
        return planned.pack(id, on: day.key) ?? packs[id]
    }

    /// The day's packs, in order.
    public func packs(on day: PlanDay, planned: PlanPacks) -> [Pack] {
        packIds(on: day.key, planned: planned).compactMap { pack($0, on: day, planned: planned) }
    }

    /// Stores `ids` as the day's packs; the plan's own list clears the change.
    public mutating func setPackIds(_ ids: [String], on dayKey: String, planned: PlanPacks) {
        dayPacks[dayKey] = ids == planned.ids(on: dayKey) ? nil : ids
    }

    /// Puts a pack on a day, after what is there.
    public mutating func addPack(_ id: String, to dayKey: String, planned: PlanPacks) {
        let ids = packIds(on: dayKey, planned: planned)
        guard !ids.contains(id) else { return }
        setPackIds(ids + [id], on: dayKey, planned: planned)
    }

    /// Takes a pack off a day. The gym workout stays.
    public mutating func removePack(_ id: String, from dayKey: String, planned: PlanPacks) {
        guard id != Pack.mainId else { return }
        setPackIds(packIds(on: dayKey, planned: planned).filter { $0 != id }, on: dayKey, planned: planned)
    }

    /// Creates or changes a pack of the user's. A new one gets an id from its name; a pack of the plan's, once
    /// edited, becomes a pack of the user's that takes its place on `dayKey`. Returns the id it is stored under.
    @discardableResult
    public mutating func savePack(_ pack: Pack, on dayKey: String? = nil, planned: PlanPacks) -> String {
        var pack = pack
        let isPlans = pack.id == Pack.runId || dayKey.map { planned.pack(pack.id, on: $0) != nil } == true
        let replaced = isPlans ? pack.id : nil
        if pack.id.isEmpty || isPlans || pack.id == Pack.mainId {
            pack.id = Pack.newId(name: pack.name, taken: Set(packs.keys))
        }
        packs[pack.id] = pack
        if let dayKey {
            let ids = packIds(on: dayKey, planned: planned)
            if let replaced, ids.contains(replaced) {
                setPackIds(ids.map { $0 == replaced ? pack.id : $0 }, on: dayKey, planned: planned)
            } else if !ids.contains(pack.id) {
                setPackIds(ids + [pack.id], on: dayKey, planned: planned)
            }
        }
        return pack.id
    }

    /// Deletes a pack of the user's and takes it off every day. Sessions of it stay in History.
    public mutating func deletePack(_ id: String) {
        packs[id] = nil
        for (key, ids) in dayPacks where ids.contains(id) {
            dayPacks[key] = ids.filter { $0 != id }
        }
    }
}
