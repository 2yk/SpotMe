import Foundation

/// A run done in parts: an easy warm up, reps of a set distance with a walk between them, and a cool down.
public struct RunIntervals: Codable, Hashable, Sendable {
    public var warmupSec: Int
    public var reps: Int
    public var repMeters: Int
    /// The speed to run the reps at.
    public var kmh: Double
    public var walkSec: Int
    public var cooldownSec: Int

    public init(warmupSec: Int, reps: Int, repMeters: Int, kmh: Double, walkSec: Int, cooldownSec: Int) {
        self.warmupSec = warmupSec
        self.reps = reps
        self.repMeters = repMeters
        self.kmh = kmh
        self.walkSec = walkSec
        self.cooldownSec = cooldownSec
    }

    /// "6 × 400 m".
    public var title: String { "\(reps) × \(repMeters) m" }
    /// The target pace, in seconds per kilometre: 360 at 10 km/h.
    public var paceSecPerKm: Int { Int((3600 / kmh).rounded()) }
    /// How long a rep takes at the target: 144 s for 400 m at 10 km/h.
    public var repSeconds: Int { Int((Double(repMeters) * 3.6 / kmh).rounded()) }

    /// The parts in order. Indoors a rep is timed at the target speed: a wrist can't measure a treadmill.
    public func parts(indoors: Bool) -> [RunPart] {
        var parts: [RunPart] = []
        if warmupSec > 0 { parts.append(RunPart(kind: .warmUp, seconds: warmupSec)) }
        for rep in stride(from: 1, through: reps, by: 1) {
            parts.append(RunPart(kind: .run, rep: rep, seconds: indoors ? repSeconds : nil,
                                 meters: indoors ? nil : repMeters))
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
