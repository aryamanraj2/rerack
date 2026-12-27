import Foundation
import Testing
@testable import SessionCore

/// SplitMix64, so a failing seed fails again.
struct SeededGenerator: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

struct EngineFuzzTests {
    let f: EngineFixture
    init() throws { f = try EngineFixture() }

    struct Done: Hashable { var set: SessionSet; var exercise: String }

    func done(_ session: Session) -> [Done] {
        session.blocks.flatMap { block in
            block.sets.filter { $0.logged != nil }.map { Done(set: $0, exercise: block.exercise.id) }
        }
    }

    func randomSession(_ g: inout SeededGenerator) -> Session {
        var blocks: [Block] = []
        for exercise in f.catalog.shuffled(using: &g).prefix(Int.random(in: 1...9, using: &g)) {
            let logged = [0, 0, 0, 1, 2, 5].randomElement(using: &g)!
            let sets = (0..<Int.random(in: 1...5, using: &g)).map { i in
                SessionSet(kind: SetKind.allCases.randomElement(using: &g)!, targetReps: Int.random(in: 5...15, using: &g),
                           targetKg: 40, logged: i < logged ? LoggedSet(kg: 40, reps: i + 5, at: f.at(Double(i))) : nil)
            }
            let joins = !blocks.isEmpty && Int.random(in: 0..<4, using: &g) == 0
            if joins, blocks[blocks.count - 1].supersetId == nil { blocks[blocks.count - 1].supersetId = UUID() }
            blocks.append(Block(exercise: exercise, sets: sets, restSeconds: 90,
                                supersetId: joins ? blocks.last?.supersetId : nil))
        }
        return f.session(blocks, limit: Bool.random(using: &g) ? Int.random(in: 5...90, using: &g) : nil,
                         avoid: Pattern.allCases.shuffled(using: &g).prefix([0, 0, 1, 4].randomElement(using: &g)!).map { $0 })
    }

    func randomGym(_ g: inout SeededGenerator) -> GymView {
        let trouble = Int.random(in: 0...9, using: &g)
        var gym = f.gym
        // Not over the dictionary: its order changes from run to run, and a failing seed has to fail again.
        for count in f.seed.gym.stations where Int.random(in: 0..<10, using: &g) < trouble {
            gym.stations[count.station] = switch Int.random(in: 0..<6, using: &g) {
            case 0: .gone
            case 1: nil
            default: .busy(until: f.at(Double.random(in: -5...60, using: &g)))
            }
        }
        return gym
    }

    /// True when a lift is waited for longer than one setup while later work could have started.
    func waitsNextToFreeWork(_ session: Session, gym: GymView) -> Bool {
        let units = Engine.units(of: session.blocks).filter { !$0.isDone }
        let slots = Engine.timeline(session, gym: gym, config: f.config, now: f.start)
        var cursor = f.start
        for (i, unit) in units.enumerated() {
            guard let slot = slots.first(where: { unit.contains($0.blockId) }) else { return true }
            let later = units[(i + 1)...]
            if slot.waitMinutes > f.config.timing.setupMinutes,
               later.contains(where: { ($0.freeAt(in: gym) ?? .distantFuture) <= cursor }) { return true }
            cursor = slot.endsAt
        }
        return false
    }

    @Test func randomSessionsKeepEveryPromise() throws {
        for seed in UInt64(1)...2000 {
            var g = SeededGenerator(state: seed)
            let session = randomSession(&g)
            let gym = randomGym(&g)
            let needed = session.blocks.flatMap(\.exercise.stations)
            let station = (Bool.random(using: &g) ? needed.randomElement(using: &g) : nil)
                ?? Station.allCases.randomElement(using: &g)!
            let lastKg = Dictionary(uniqueKeysWithValues: f.catalog.shuffled(using: &g).prefix(20).map { ($0.id, 30.0) })
            let avoided = Set(session.avoid.map(\.pattern))

            for reason in TakenReason.allCases {
                let marked = gym.marking(station, reason, now: f.start, config: f.config)
                let moves = f.moves(session, station, reason, gym: gym, lastKg: lastKg)
                let again = f.moves(session, station, reason, gym: gym, lastKg: lastKg)
                let context: Comment = "seed \(seed), \(station) \(reason), \(moves.map(\.id))"

                #expect((1...4).contains(moves.count), context)
                #expect(Set(moves.map(\.id)).count == moves.count, context)
                #expect(moves.map(\.id) == again.map(\.id), context)
                #expect(moves.map(\.session.lifts) == again.map(\.session.lifts), context)

                for move in moves {
                    let result = move.session
                    let note: Comment = "seed \(seed), \(station) \(reason), \(move.id)"
                    #expect(Set(done(result)) == Set(done(session)), note)
                    #expect(done(result).count == done(session).count, note)
                    #expect(Set(result.allSets.map(\.id)).count == result.allSets.count, note)
                    #expect(Set(result.blocks.map(\.id)).count == result.blocks.count, note)
                    #expect(result.blocks.allSatisfy { !$0.sets.isEmpty }, note)

                    let left = result.blocks.filter { !$0.isDone }
                    #expect(left.allSatisfy { !avoided.contains($0.exercise.pattern) }, note)
                    let slots = Engine.timeline(result, gym: marked, config: f.config, now: f.start)
                    #expect(slots.map(\.blockId) == left.map(\.id), note)
                    #expect(move.finishAt == slots.last?.endsAt ?? f.start, note)
                    for (slot, block) in zip(slots, left) {
                        switch marked.availability(of: block.exercise, planned: true) {
                        case .free: break
                        case .busy(let until): #expect(slot.startsAt >= until, note)
                        case .gone: Issue.record("\(block.exercise.name) is on a station that is gone, \(note)")
                        }
                    }
                    let names = Set(session.blocks.map(\.exercise.name))
                    #expect(names.isSuperset(of: move.dropped), note)
                    let blocked = session.blocks.first {
                        !$0.isDone && $0.exercise.stations.contains(station) && !avoided.contains($0.exercise.pattern)
                    }
                    if move.title == "Keep the order", let blocked {
                        #expect(left.contains { $0.id == blocked.id }, note)
                    }
                    if move.kind != .wait, let first = slots.first, first.waitMinutes > f.config.timing.setupMinutes {
                        #expect(move.when.contains("You stand and wait about"), note)
                    }
                    if move.title.hasSuffix(" first") {
                        #expect(try #require(slots.first).waitMinutes <= f.config.timing.setupMinutes, note)
                    }
                    if moves.map(\.kind) == [.finish] {
                        let doable = session.blocks.filter {
                            !$0.isDone && !avoided.contains($0.exercise.pattern)
                                && marked.availability(of: $0.exercise, planned: true) != .gone
                        }
                        let isCompoundLeft = doable.contains { $0.exercise.pattern.isCompound }
                        #expect(!isCompoundLeft || Engine.units(of: doable).count == 1, note)
                    }
                    if move.kind != .wait, move.title != "Keep the order" {
                        #expect(!waitsNextToFreeWork(result, gym: marked), note)
                    }
                    #expect(Engine.undo(result, to: session) == session, note)

                    guard let block = result.blocks.firstIndex(where: { !$0.isDone }),
                          let set = result.blocks[block].sets.firstIndex(where: { $0.logged == nil }) else { continue }
                    var later = result
                    later.log(block, set, at: f.at(3))
                    let undone = Engine.undo(later, to: session)
                    let sets = { (s: Session) in Set(self.done(s).map { [$0.exercise, "\($0.set.logged!)"] }) }
                    #expect(sets(undone) == sets(later), note)
                    #expect(done(undone).count == done(session).count + 1, note)
                    #expect(Set(undone.blocks.map(\.id)).count == undone.blocks.count, note)
                }
            }
        }
    }
}
