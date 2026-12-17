import Foundation

/// A run done in parts: an easy warm up, the run itself (one stretch, or reps with a walk between them) and a
/// cool down. A rep is so many metres, or so many seconds.
public struct RunIntervals: Codable, Hashable, Sendable {
    public var warmupSec: Int
    public var reps: Int
    public var repMeters: Int?
    public var repSec: Int?
    /// The speed to run at, or the slower end of it.
    public var kmh: Double?
    /// The faster end, when the plan gives a range.
    public var maxKmh: Double?
    /// What to hold to when the plan gives no speed: "HR 132–143".
    public var target: String?
    public var walkSec: Int
    public var cooldownSec: Int

    public init(warmupSec: Int, reps: Int, repMeters: Int? = nil, repSec: Int? = nil, kmh: Double? = nil,
                maxKmh: Double? = nil, target: String? = nil, walkSec: Int = 0, cooldownSec: Int) {
        self.warmupSec = warmupSec
        self.reps = reps
        self.repMeters = repMeters
        self.repSec = repSec
        self.kmh = kmh
        self.maxKmh = maxKmh
        self.target = target
        self.walkSec = walkSec
        self.cooldownSec = cooldownSec
    }

    /// "6 × 400 m", or the one run's "15 min" or "5 km".
    public var title: String {
        let rep: String
        if let repSec {
            rep = "\(repSec / 60) min"
        } else {
            let meters = repMeters ?? 0
            rep = meters >= 1000 && meters % 1000 == 0 ? "\(meters / 1000) km" : "\(meters) m"
        }
        return reps > 1 ? "\(reps) × \(rep)" : rep
    }

    /// The target pace, in seconds per kilometre: 360 at 10 km/h. nil when the plan gives no speed.
    public var paceSecPerKm: Int? { kmh.map { Int((3600 / $0).rounded()) } }

    /// How long a rep takes: its own time, or its distance at the target speed (144 s for 400 m at 10 km/h).
    /// nil for a distance with no speed to time it by.
    public var repSeconds: Int? {
        if let repSec { return repSec }
        guard let repMeters, let kmh else { return nil }
        return Int((Double(repMeters) * 3.6 / kmh).rounded())
    }

    /// The parts in order. Indoors a distance is timed at the target speed, since a wrist can't measure a
    /// treadmill; with no speed to go by, the watch's own estimate of the distance has to do.
    public func parts(indoors: Bool) -> [RunPart] {
        var parts: [RunPart] = []
        if warmupSec > 0 { parts.append(RunPart(kind: .warmUp, seconds: warmupSec)) }
        let seconds = repSec ?? (indoors ? repSeconds : nil)
        for rep in stride(from: 1, through: reps, by: 1) {
            parts.append(RunPart(kind: .run, rep: rep, seconds: seconds, meters: seconds == nil ? repMeters : nil))
            if rep < reps, walkSec > 0 { parts.append(RunPart(kind: .walk, rep: rep, seconds: walkSec)) }
        }
        if cooldownSec > 0 { parts.append(RunPart(kind: .coolDown, seconds: cooldownSec)) }
        return parts
    }
}

/// One part of a run: it ends after `seconds`, or once `meters` are covered.
public struct RunPart: Equatable, Sendable {
    public enum Kind: Equatable, Sendable {
        case warmUp, run, walk, coolDown
    }

    public var kind: Kind
    /// The rep being run, or just run while walking, from 1; 0 outside the reps.
    public var rep: Int
    public var seconds: Int?
    public var meters: Int?

    public init(kind: Kind, rep: Int = 0, seconds: Int? = nil, meters: Int? = nil) {
        self.kind = kind
        self.rep = rep
        self.seconds = seconds
        self.meters = meters
    }
}

/// Where a run in parts has got to, in the session's own time (pauses left out) and distance.
public struct RunPosition: Codable, Equatable, Sendable {
    public var index: Int
    public var startSeconds: TimeInterval
    /// The distance when the part began; nil until the watch has measured any.
    public var startMeters: Double?

    public init(index: Int = 0, startSeconds: TimeInterval = 0, startMeters: Double? = nil) {
        self.index = index
        self.startSeconds = startSeconds
        self.startMeters = startMeters
    }
}
