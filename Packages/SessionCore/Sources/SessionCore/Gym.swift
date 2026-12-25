import Foundation

// Contract types. Only the orchestrator edits this file. See docs/CONTRACTS.md.

/// The shared state of one gym. The server sends all of it on every change.
public struct GymState: Codable, Sendable, Hashable {
    public var gymId: String
    /// Goes up by one on every change. Ignore a state older than the one on screen.
    public var rev: Int
    /// The server clock decides all shared times.
    public var serverTime: Date
    public var members: [Member]
    public var stations: [StationState]
    public var workIns: [WorkIn]

    public init(gymId: String, rev: Int, serverTime: Date, members: [Member],
                stations: [StationState], workIns: [WorkIn]) {
        self.gymId = gymId
        self.rev = rev
        self.serverTime = serverTime
        self.members = members
        self.stations = stations
        self.workIns = workIns
    }
}

public struct Member: Codable, Sendable, Hashable, Identifiable {
    public var id: String
    public var name: String
    /// Always shown as "Simulated" in the app.
    public var simulated: Bool
    public var online: Bool

    public init(id: String, name: String, simulated: Bool = false, online: Bool = true) {
        self.id = id
        self.name = name
        self.simulated = simulated
        self.online = online
    }
}

public struct StationState: Codable, Sendable, Hashable, Identifiable {
    public var station: Station
    /// How many the gym has.
    public var count: Int
    /// count - members using it - units reported taken. Never below 0. Always 0 when broken.
    public var free: Int
    public var broken: Bool
    /// When the next one should free up. Nil when one is free now, or when it is broken.
    public var freeAt: Date?
    public var users: [StationUse]
    public var reports: [StationReport]
    /// Member ids, first in line first.
    public var queue: [String]
    /// The member whose turn it is to claim a freed station, until `heldUntil`.
    public var heldFor: String?
    public var heldUntil: Date?

    public var id: Station { station }

    public init(station: Station, count: Int, free: Int, broken: Bool = false, freeAt: Date? = nil,
                users: [StationUse] = [], reports: [StationReport] = [], queue: [String] = [],
                heldFor: String? = nil, heldUntil: Date? = nil) {
        self.station = station
        self.count = count
        self.free = free
        self.broken = broken
        self.freeAt = freeAt
        self.users = users
        self.reports = reports
        self.queue = queue
        self.heldFor = heldFor
        self.heldUntil = heldUntil
    }
}

public struct StationUse: Codable, Sendable, Hashable {
    public var memberId: String
    public var exerciseName: String
    public var setsLeft: Int
    public var freeAt: Date

    public init(memberId: String, exerciseName: String, setsLeft: Int, freeAt: Date) {
        self.memberId = memberId
        self.exerciseName = exerciseName
        self.setsLeft = setsLeft
        self.freeAt = freeAt
    }
}

/// A manual "taken". Covers people without the app.
public struct StationReport: Codable, Sendable, Hashable, Identifiable {
    public var id: String
    public var by: String
    public var reason: TakenReason
    /// How many were taken by people we cannot see.
    public var units: Int
    public var expiresAt: Date

    public init(id: String, by: String, reason: TakenReason, units: Int, expiresAt: Date) {
        self.id = id
        self.by = by
        self.reason = reason
        self.units = units
        self.expiresAt = expiresAt
    }
}

/// Two people sharing one station, taking alternate sets.
public struct WorkIn: Codable, Sendable, Hashable, Identifiable {
    public var id: String
    public var station: Station
    /// Exactly two.
    public var partners: [WorkInPartner]
    /// Member id of the person whose set is next.
    public var turn: String

    public init(id: String, station: Station, partners: [WorkInPartner], turn: String) {
        self.id = id
        self.station = station
        self.partners = partners
        self.turn = turn
    }
}

public struct WorkInPartner: Codable, Sendable, Hashable {
    public var memberId: String
    public var kg: Double?
    public var load: Load

    public init(memberId: String, kg: Double?, load: Load) {
        self.memberId = memberId
        self.kg = kg
        self.load = load
    }
}

/// One coder for the wire, the bundled JSON and the saved session.
/// Keys are snake_case. Times are Unix seconds.
public enum Wire {
    public static var encoder: JSONEncoder {
        let e = JSONEncoder()
        e.keyEncodingStrategy = .convertToSnakeCase
        e.dateEncodingStrategy = .secondsSince1970
        return e
    }

    public static var decoder: JSONDecoder {
        let d = JSONDecoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        d.dateDecodingStrategy = .secondsSince1970
        return d
    }
}
