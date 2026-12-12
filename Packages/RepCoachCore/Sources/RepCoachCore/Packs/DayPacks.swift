import Foundation

extension Plan {
    /// The plan's runs as packs, by day key: each "Run · NRC …" item becomes that day's outdoor run, its goal read
    /// from the item's "30 min". `self` is the plan as shipped, runs included.
    public func runPacks() -> [String: Pack] {
        var packs: [String: Pack] = [:]
        for day in days {
            guard let run = day.items.first(where: \.isRun) else { continue }
            packs[day.key] = Pack(id: Pack.runId, name: run.name, kind: .cardio, activity: .outdoorRun,
                                  goalMinutes: Self.minutes(in: run.display), note: run.note)
        }
        return packs
    }

    /// "30 min" → 30.
    static func minutes(in text: String?) -> Int? {
        guard let text, text.lowercased().contains("min") else { return nil }
        return Int(text.prefix { $0.isNumber })
    }
}

/// The user's packs and which of them are on each day.
extension PlanEdits {
    /// The pack ids on a day, in order: the user's list, else the plan's run (if it has one) before the gym
    /// workout. The gym workout is always there, and ids that no longer resolve are left out.
    public func packIds(on dayKey: String, runs: [String: Pack]) -> [String] {
        var ids = dayPacks[dayKey] ?? (runs[dayKey] == nil ? [Pack.mainId] : [Pack.runId, Pack.mainId])
        ids = ids.filter { $0 == Pack.mainId || ($0 == Pack.runId ? runs[dayKey] != nil : packs[$0] != nil) }
        if !ids.contains(Pack.mainId) { ids.append(Pack.mainId) }
        var seen = Set<String>()
        return ids.filter { seen.insert($0).inserted }
    }

    /// The pack `id` as it stands on `day`. The gym workout is named after the day.
    public func pack(_ id: String, on day: PlanDay, runs: [String: Pack]) -> Pack? {
        switch id {
        case Pack.mainId:
            return Pack(id: Pack.mainId, name: day.focus.components(separatedBy: " · ")[0], kind: .strength)
        case Pack.runId:
            return runs[day.key]
        default:
            return packs[id]
        }
    }

    /// The day's packs, in order.
    public func packs(on day: PlanDay, runs: [String: Pack]) -> [Pack] {
        packIds(on: day.key, runs: runs).compactMap { pack($0, on: day, runs: runs) }
    }

    /// Stores `ids` as the day's packs; the plan's own list clears the change.
    public mutating func setPackIds(_ ids: [String], on dayKey: String, runs: [String: Pack]) {
        let own = runs[dayKey] == nil ? [Pack.mainId] : [Pack.runId, Pack.mainId]
        dayPacks[dayKey] = ids == own ? nil : ids
    }

    /// Puts a pack on a day, after what is there.
    public mutating func addPack(_ id: String, to dayKey: String, runs: [String: Pack]) {
        let ids = packIds(on: dayKey, runs: runs)
        guard !ids.contains(id) else { return }
        setPackIds(ids + [id], on: dayKey, runs: runs)
    }

    /// Takes a pack off a day. The gym workout stays.
    public mutating func removePack(_ id: String, from dayKey: String, runs: [String: Pack]) {
        guard id != Pack.mainId else { return }
        setPackIds(packIds(on: dayKey, runs: runs).filter { $0 != id }, on: dayKey, runs: runs)
    }

    /// Creates or changes a pack of the user's. A new one gets an id from its name; the plan's run, once edited,
    /// becomes a pack of the user's that takes its place on `dayKey`. Returns the id it is stored under.
    @discardableResult
    public mutating func savePack(_ pack: Pack, on dayKey: String? = nil, runs: [String: Pack]) -> String {
        var pack = pack
        let replacesRun = pack.id == Pack.runId
        if pack.id.isEmpty || replacesRun || pack.id == Pack.mainId {
            pack.id = Pack.newId(name: pack.name, taken: Set(packs.keys))
        }
        packs[pack.id] = pack
        if let dayKey {
            let ids = packIds(on: dayKey, runs: runs)
            if replacesRun, ids.contains(Pack.runId) {
                setPackIds(ids.map { $0 == Pack.runId ? pack.id : $0 }, on: dayKey, runs: runs)
            } else if !ids.contains(pack.id) {
                setPackIds(ids + [pack.id], on: dayKey, runs: runs)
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
