import Foundation

/// The workouts plan.json itself puts on a day: the run ahead, the gym workout, then anything else.
public struct PlanPacks: Equatable, Sendable {
    /// The plan's day keys, in its order.
    public var days: [String]
    /// By day key: the plan's run.
    public var runs: [String: Pack]
    /// By day key: the plan's other workouts, in order.
    public var extras: [String: [Pack]]

    public init(days: [String] = [], runs: [String: Pack] = [:], extras: [String: [Pack]] = [:]) {
        self.days = days
        self.runs = runs
        self.extras = extras
    }

    /// The plan's own list of pack ids for a day.
    public func ids(on dayKey: String) -> [String] {
        (runs[dayKey] == nil ? [] : [Pack.runId]) + [Pack.mainId] + (extras[dayKey] ?? []).map(\.id)
    }

    /// The plan's pack `id` as put on `dayKey`: that day's run, or a circuit of any day.
    public func pack(_ id: String, on dayKey: String) -> Pack? {
        id == Pack.runId ? runs[dayKey] : pack(id)
    }

    /// The plan's circuit with this id, whichever day it is from. (Runs are each their own day's.)
    public func pack(_ id: String) -> Pack? {
        extras.values.lazy.flatMap { $0 }.first { $0.id == id }
    }

    /// The circuits the plan puts on a day.
    public func shelf(on dayKey: String) -> [Pack] {
        extras[dayKey] ?? []
    }
}

extension Plan {
    /// The plan's own packs. `self` is the plan as shipped, runs included.
    public func planPacks() -> PlanPacks {
        PlanPacks(days: days.map(\.key), runs: runPacks(),
                  extras: Dictionary(days.compactMap { day in day.packs.map { (day.key, $0) } },
                                     uniquingKeysWith: { first, _ in first }))
    }

    /// The plan's runs and walks as packs, by day key: each "Run · …" or "Walk · …" item becomes that day's
    /// outdoor run or walk, its goal read from the item's "30 min" or "5 km". `self` is the plan as shipped.
    public func runPacks() -> [String: Pack] {
        var packs: [String: Pack] = [:]
        for day in days {
            guard let run = day.items.first(where: { $0.isRun || $0.isWalk }) else { continue }
            packs[day.key] = Pack(id: Pack.runId, name: run.name, kind: .cardio,
                                  activity: run.isWalk ? .outdoorWalk : .outdoorRun,
                                  goalMinutes: Self.minutes(in: run.display),
                                  goalKm: Self.kilometres(in: run.display), note: run.note,
                                  runIntervals: run.runIntervals)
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
    /// workouts). Ids that no longer resolve are left out; the gym workout is always there.
    public func packIds(on dayKey: String, planned: PlanPacks) -> [String] {
        var ids = (dayPacks[dayKey] ?? planned.ids(on: dayKey))
            .filter { $0 == Pack.mainId || planned.pack($0, on: dayKey) != nil || packs[$0] != nil }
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

    /// What the day is done as, in order: each is one workout. All its strength work is one list of exercises,
    /// which holds the day's own and those of any strength pack on the day; its runs and circuits stand beside it.
    public func sessions(on day: PlanDay, planned: PlanPacks) -> [Pack] {
        let exercises = combined(day, planned: planned).items
        return packs(on: day, planned: planned).compactMap { pack in
            var pack = pack
            if pack.isMain {
                pack.items = exercises
            } else if pack.kind == .strength {
                return nil
            }
            return pack
        }
    }

    /// `day` with the exercises of the strength packs on it after its own; one it has already isn't added twice.
    public func combined(_ day: PlanDay, planned: PlanPacks) -> PlanDay {
        var day = day
        var listed = Set(day.items.map(\.exerciseId))
        for pack in packs(on: day, planned: planned) where pack.kind == .strength && !pack.isMain {
            day.items += (pack.items ?? []).filter { listed.insert($0.exerciseId).inserted }
        }
        return day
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

    /// The day keys a pack is on, in the plan's order.
    public func days(holding id: String, planned: PlanPacks) -> [String] {
        planned.days.filter { packIds(on: $0, planned: planned).contains(id) }
    }

    /// Puts a pack on exactly these days: added after what is there, taken off the others.
    public mutating func setDays(_ dayKeys: Set<String>, of id: String, planned: PlanPacks) {
        for key in planned.days {
            if dayKeys.contains(key) {
                addPack(id, to: key, planned: planned)
            } else if packIds(on: key, planned: planned).contains(id) {
                removePack(id, from: key, planned: planned)
            }
        }
    }

    /// Creates or changes a pack of the user's, and puts it on `dayKey`. A new one gets an id from its name; a pack
    /// of the plan's, once edited, becomes a pack of the user's that takes its place wherever it was. Returns the id
    /// it is stored under.
    @discardableResult
    public mutating func savePack(_ pack: Pack, on dayKey: String? = nil, planned: PlanPacks) -> String {
        var pack = pack
        let isRun = pack.id == Pack.runId
        let replaced = isRun || planned.pack(pack.id) != nil ? pack.id : nil
        // Each day's run has the same id, so only the day it was edited on changes.
        var targets = replaced == nil ? [] : isRun ? [] : days(holding: pack.id, planned: planned)
        if let dayKey, !targets.contains(dayKey) { targets.append(dayKey) }
        if pack.id.isEmpty || replaced != nil || pack.id == Pack.mainId {
            pack.id = Pack.newId(name: pack.name, taken: Set(packs.keys))
        }
        packs[pack.id] = pack
        for key in targets {
            let ids = packIds(on: key, planned: planned)
            if let replaced, ids.contains(replaced) {
                setPackIds(ids.map { $0 == replaced ? pack.id : $0 }, on: key, planned: planned)
            } else if !ids.contains(pack.id) {
                setPackIds(ids + [pack.id], on: key, planned: planned)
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
