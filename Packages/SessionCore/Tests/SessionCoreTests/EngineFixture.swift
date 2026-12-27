import Foundation
import Testing
@testable import SessionCore

/// The shared data files, plus short ways to build sessions from them.
struct EngineFixture {
    struct Seed: Decodable {
        struct Item: Decodable { var exerciseId: String; var sets, reps: Int }
        struct Routine: Decodable { var name: String; var items: [Item] }
        struct Count: Decodable { var station: Station }
        struct Gym: Decodable { var stations: [Count] }
        var gym: Gym
        var routines: [Routine]
    }

    let config: Config
    let catalog: [Exercise]
    let seed: Seed
    let start = Date(timeIntervalSince1970: 1_798_200_000)

    init() throws {
        config = try load(Config.self, "data/config.json")
        catalog = try load([Exercise].self, "data/exercises.json")
        seed = try load(Seed.self, "data/seed.json")
    }

    /// Every station of the seed gym, all free.
    var gym: GymView {
        GymView(stations: Dictionary(uniqueKeysWithValues: seed.gym.stations.map { ($0.station, .free) }))
    }

    func at(_ minutes: Double) -> Date { start.addingTimeInterval(minutes * 60) }

    func exercise(_ id: String) throws -> Exercise {
        try #require(catalog.first { $0.id == id }, "no exercise \(id)")
    }

    func block(_ id: String, sets: Int = 3, logged: Int = 0, superset: UUID? = nil) throws -> Block {
        Block(exercise: try exercise(id), sets: (0..<sets).map { i in
            SessionSet(targetReps: 10, targetKg: 50,
                       logged: i < logged ? LoggedSet(kg: 50, reps: 10 - i, at: at(-5)) : nil)
        }, restSeconds: 150, supersetId: superset)
    }

    func session(_ blocks: [Block], limit: Int? = nil, avoid: [Pattern] = []) -> Session {
        Session(name: "Test", startedAt: start, timeLimitMinutes: limit, blocks: blocks,
                avoid: avoid.map { AvoidTag(pattern: $0, because: "tight") })
    }

    func push(benchLogged: Int = 0, limit: Int? = nil, avoid: [Pattern] = []) throws -> Session {
        let items = try #require(seed.routines.first { $0.name == "Push" }).items
        return session(try items.map {
            try block($0.exerciseId, sets: $0.sets, logged: $0.exerciseId == "bench-press" ? benchLogged : 0)
        }, limit: limit, avoid: avoid)
    }

    func moves(_ session: Session, _ station: Station, _ reason: TakenReason, gym: GymView? = nil,
               catalog: [Exercise]? = nil, lastKg: [String: Double] = [:]) -> [Move] {
        Engine.moves(session, taken: station, reason: reason, gym: gym ?? self.gym,
                     catalog: catalog ?? self.catalog, lastKg: lastKg, config: config, now: start)
    }

    func minutes(_ date: Date) -> Double { date.timeIntervalSince(start) / 60 }
}

extension [Move] {
    func first(_ kind: MoveKind) throws -> Move {
        try #require(first { $0.kind == kind }, "no \(kind) in \(map(\.id))")
    }
}

extension Session {
    var lifts: [String] { blocks.map(\.exercise.id) }
    var allSets: [SessionSet] { blocks.flatMap(\.sets) }

    mutating func log(_ block: Int, _ set: Int, kg: Double = 60, at: Date) {
        blocks[block].sets[set].logged = LoggedSet(kg: kg, reps: 9, at: at)
    }
}

func isClose(_ a: Double, _ b: Double) -> Bool { abs(a - b) < 0.01 }
