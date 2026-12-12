import Foundation

/// The workouts plan.json itself puts on a day: the run ahead, the list split into small packs (or the one gym
/// workout), then anything else.
public struct PlanPacks: Equatable, Sendable {
    /// The plan's day keys, in its order.
    public var days: [String]
    /// By day key: the plan's run.
    public var runs: [String: Pack]
    /// By day key: the day's list as small strength packs. A day without any has one gym workout instead.
    public var parts: [String: [Pack]]
    /// By day key: the plan's other workouts, in order.
    public var extras: [String: [Pack]]

    public init(days: [String] = [], runs: [String: Pack] = [:], parts: [String: [Pack]] = [:],
                extras: [String: [Pack]] = [:]) {
        self.days = days
        self.runs = runs
        self.parts = parts
        self.extras = extras
    }

    /// The plan's own list of pack ids for a day.
    public func ids(on dayKey: String) -> [String] {
        (runs[dayKey] == nil ? [] : [Pack.runId]) + (parts[dayKey]?.map(\.id) ?? [Pack.mainId])
            + (extras[dayKey] ?? []).map(\.id)
    }

    /// The plan's pack `id` as put on `dayKey`: that day's run, or a small pack or circuit of any day.
    public func pack(_ id: String, on dayKey: String) -> Pack? {
        id == Pack.runId ? runs[dayKey] : pack(id)
    }

    /// The plan's small pack or circuit with this id, whichever day it is from. (Runs are each their own day's.)
    public func pack(_ id: String) -> Pack? {
        (Array(parts.values) + Array(extras.values)).lazy.flatMap { $0 }.first { $0.id == id }
    }

    /// The small packs and circuits the plan puts on a day.
    public func shelf(on dayKey: String) -> [Pack] {
        (parts[dayKey] ?? []) + (extras[dayKey] ?? [])
    }

    /// The same plan with `dayKey`'s list as one gym workout again: a day already logged that way.
    public func whole(_ dayKey: String) -> PlanPacks {
        var copy = self
        copy.parts[dayKey] = nil
        return copy
    }
}

extension Plan {
    /// The plan's own packs. `self` is the plan as shipped, runs included.
    public func planPacks() -> PlanPacks {
        PlanPacks(days: days.map(\.key), runs: runPacks(),
                  parts: Dictionary(days.compactMap { day in
                      day.parts.map { parts in (day.key, parts.map { day.pack($0) }) }
                  }, uniquingKeysWith: { first, _ in first }),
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

extension PlanDay {
    /// A small pack of this day's list, its items in the day's order.
    func pack(_ part: PlanPart) -> Pack {
        let ids = Set(part.exerciseIds)
        return Pack(id: part.id, name: part.name, kind: .strength, items: items.filter { ids.contains($0.exerciseId) })
    }
}

/// The user's packs and which of them are on each day.
extension PlanEdits {
    /// The pack ids on a day, in order: the user's list, else the plan's (its run, its small packs or the gym
    /// workout, its other workouts). Ids that no longer resolve are left out; a day the plan doesn't split always
    /// has its gym workout.
    public func packIds(on dayKey: String, planned: PlanPacks) -> [String] {
        let parts = planned.parts[dayKey]?.map(\.id) ?? []
        var ids = dayPacks[dayKey] ?? planned.ids(on: dayKey)
        // A list saved while the day was one gym workout: the small packs take its place.
        if !parts.isEmpty { ids = ids.flatMap { $0 == Pack.mainId ? parts : [$0] } }
        ids = ids.filter { $0 == Pack.mainId || planned.pack($0, on: dayKey) != nil || packs[$0] != nil }
        if parts.isEmpty, !ids.contains(Pack.mainId) { ids.append(Pack.mainId) }
        var seen = Set<String>()
        return ids.filter { seen.insert($0).inserted }
    }

    /// The pack `id` as it stands on `day`. The gym workout is named after the day; the day's own small packs take
    /// their exercises from the day as it is now.
    public func pack(_ id: String, on day: PlanDay, planned: PlanPacks) -> Pack? {
        if id == Pack.mainId {
            return Pack(id: Pack.mainId, name: day.focus.components(separatedBy: " · ")[0], kind: .strength)
        }
        if let parts = planned.parts[day.key], let index = parts.firstIndex(where: { $0.id == id }) {
            var part = parts[index]
            let own = Set((part.items ?? []).map(\.exerciseId))
            // The last pack also takes anything on the day that is in no pack.
            let listed = Set(parts.flatMap { $0.items ?? [] }.map(\.exerciseId))
            let last = index == parts.count - 1
            part.items = day.items.filter {
                own.contains($0.exerciseId) || (last && !$0.isRun && !listed.contains($0.exerciseId))
            }
            return part.items?.isEmpty == false ? part : nil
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
