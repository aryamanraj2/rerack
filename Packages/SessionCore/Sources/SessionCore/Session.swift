import Foundation

// Contract types. Only the orchestrator edits this file. See docs/CONTRACTS.md.

public struct Exercise: Codable, Sendable, Hashable, Identifiable {
    public var id: String
    public var name: String
    public var muscle: Muscle
    public var alsoWorks: [Muscle]
    public var pattern: Pattern
    /// Every station here is needed at the same time. Empty means it can be done anywhere.
    public var stations: [Station]
    public var load: Load

    public init(id: String, name: String, muscle: Muscle, alsoWorks: [Muscle] = [],
                pattern: Pattern, stations: [Station], load: Load) {
        self.id = id
        self.name = name
        self.muscle = muscle
        self.alsoWorks = alsoWorks
        self.pattern = pattern
        self.stations = stations
        self.load = load
    }
}

public enum SetKind: String, Codable, Sendable, CaseIterable {
    case warmup, normal, drop, failure
}

public struct LoggedSet: Codable, Sendable, Hashable {
    /// Total on the bar including the bar, or one dumbbell, or added weight for bodyweight work.
    public var kg: Double?
    public var reps: Int
    public var at: Date

    public init(kg: Double?, reps: Int, at: Date) {
        self.kg = kg
        self.reps = reps
        self.at = at
    }
}

public struct SessionSet: Codable, Sendable, Hashable, Identifiable {
    public var id: UUID
    public var kind: SetKind
    public var targetReps: Int
    /// Nil shows as blank. A load is never guessed.
    public var targetKg: Double?
    public var logged: LoggedSet?

    public init(id: UUID = UUID(), kind: SetKind = .normal, targetReps: Int,
                targetKg: Double? = nil, logged: LoggedSet? = nil) {
        self.id = id
        self.kind = kind
        self.targetReps = targetReps
        self.targetKg = targetKg
        self.logged = logged
    }
}

/// One exercise in a session. It keeps its id through every reroute, so the list can animate it.
public struct Block: Codable, Sendable, Hashable, Identifiable {
    public var id: UUID
    public var exercise: Exercise
    public var sets: [SessionSet]
    public var restSeconds: Int
    /// Blocks that share this id are done as a superset and sit next to each other.
    public var supersetId: UUID?
    public var note: String
    /// Set when this block replaced another exercise.
    public var swappedFrom: Exercise?

    public init(id: UUID = UUID(), exercise: Exercise, sets: [SessionSet], restSeconds: Int,
                supersetId: UUID? = nil, note: String = "", swappedFrom: Exercise? = nil) {
        self.id = id
        self.exercise = exercise
        self.sets = sets
        self.restSeconds = restSeconds
        self.supersetId = supersetId
        self.note = note
        self.swappedFrom = swappedFrom
    }

    public var remainingSets: [SessionSet] { sets.filter { $0.logged == nil } }
    public var isDone: Bool { sets.allSatisfy { $0.logged != nil } }
}

public struct AvoidTag: Codable, Sendable, Hashable {
    public var pattern: Pattern
    /// The note that caused it, shown on the tag.
    public var because: String

    public init(pattern: Pattern, because: String) {
        self.pattern = pattern
        self.because = because
    }
}

/// The whole live workout. A value, so Undo is keeping the old one.
public struct Session: Codable, Sendable, Hashable, Identifiable {
    public var id: UUID
    public var name: String
    /// Nil for an empty start.
    public var routineId: UUID?
    public var startedAt: Date
    /// Minutes I have today. Nil means no limit.
    public var timeLimitMinutes: Int?
    /// In the order they will be done.
    public var blocks: [Block]
    public var avoid: [AvoidTag]

    public init(id: UUID = UUID(), name: String, routineId: UUID? = nil, startedAt: Date,
                timeLimitMinutes: Int? = nil, blocks: [Block] = [], avoid: [AvoidTag] = []) {
        self.id = id
        self.name = name
        self.routineId = routineId
        self.startedAt = startedAt
        self.timeLimitMinutes = timeLimitMinutes
        self.blocks = blocks
        self.avoid = avoid
    }
}

/// The three buttons on the Taken sheet.
public enum TakenReason: String, Codable, Sendable, CaseIterable {
    case occupied, queue, broken
}

public enum MoveKind: String, Codable, Sendable {
    case shuffle, swap, wait, split, skip, finish
}

/// One legal way to rearrange the session. `session` is the result, ready to show.
public struct Move: Codable, Sendable, Hashable, Identifiable {
    /// Stable for the same input: "shuffle", "wait", "split", "skip", "finish" or "swap:<exercise id>".
    public var id: String
    public var kind: MoveKind
    /// Short and plain: "Do flyes first", "Swap to Smith press".
    public var title: String
    /// The condition under which this move is right. Sent to Prism as the option text.
    public var when: String
    public var session: Session
    public var finishAt: Date
    /// Names of work trimmed to fit the time limit.
    public var dropped: [String]

    public init(id: String, kind: MoveKind, title: String, when: String, session: Session,
                finishAt: Date, dropped: [String] = []) {
        self.id = id
        self.kind = kind
        self.title = title
        self.when = when
        self.session = session
        self.finishAt = finishAt
        self.dropped = dropped
    }
}
