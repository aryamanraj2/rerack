import Foundation

/// data/config.json. Every starting guess lives there, so it can be tuned in one place.
public struct Config: Codable, Sendable, Hashable {
    public struct Timing: Codable, Sendable, Hashable {
        public var compoundSetMinutes, isolationSetMinutes, setupMinutes: Double
        public var occupiedMinutes, queueMinutes, workInMaxWaitMinutes, holdSeconds: Double
    }
    public struct Rest: Codable, Sendable, Hashable { public var compoundSeconds, isolationSeconds: Int }
    public struct Fatigue: Codable, Sendable, Hashable { public var perSet, cap: Double }
    public struct TargetMiss: Codable, Sendable, Hashable { public var reps: Int; public var drop: Double }
    public struct Prism: Codable, Sendable, Hashable {
        public var applyAt, suggestAt, avoidAt: Double
        public var timeoutMs, maxMoves, recentMoves: Int
    }
    public struct Tub: Codable, Sendable, Hashable { public var confirmBelow, proteinGPerKg: Double }

    public var timing: Timing
    public var rest: Rest
    public var fatigue: Fatigue
    public var targetMiss: TargetMiss
    public var platesKg: [Double]
    public var prism: Prism
    public var tub: Tub
}
