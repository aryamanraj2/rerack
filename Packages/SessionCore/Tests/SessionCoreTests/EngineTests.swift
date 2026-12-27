import Foundation
import Testing
@testable import SessionCore

struct EngineTests {
    let f: EngineFixture
    init() throws { f = try EngineFixture() }

    // MARK: Timeline

    @Test func pushTimelineMatchesTheWorkedExample() throws {
        let slots = Engine.timeline(try f.push(), gym: f.gym, config: f.config, now: f.start)
        let ends = [13.5, 24.0, 34.5, 41.7, 50.8, 58.0]
        try #require(slots.count == ends.count)
        for (slot, end) in zip(slots, ends) { #expect(isClose(f.minutes(slot.endsAt), end)) }
        #expect(slots.allSatisfy { $0.waitMinutes == 0 })
    }

    @Test func liftInProgressAddsNoSetupAndWarmUpsAreShort() throws {
        var session = try f.push(benchLogged: 1)
        session.blocks[0].sets[1].kind = .warmup
        let slots = Engine.timeline(session, gym: f.gym, config: f.config, now: f.start)
        #expect(isClose(f.minutes(try #require(slots.first).endsAt), 1.9 + 3 + 3))
        #expect(isClose(f.minutes(try #require(slots.dropFirst().first).endsAt), 7.9 + 10.5))
    }

    @Test func supersetSharesOneSlotAndWaitsForItsStation() throws {
        let pair = UUID()
        let session = f.session([try f.block("bench-press", superset: pair),
                                 try f.block("dumbbell-lateral-raise", superset: pair)])
        var gym = f.gym
        gym.stations[.dumbbells] = .busy(until: f.at(5))
        let slots = Engine.timeline(session, gym: gym, config: f.config, now: f.start)
        try #require(slots.count == 2)
        for slot in slots {
            #expect(isClose(f.minutes(slot.startsAt), 5))
            #expect(isClose(slot.waitMinutes, 5))
            #expect(isClose(f.minutes(slot.endsAt), 5 + 10.5 + 7.2))
        }
    }

    @Test func finishIsNowWhenNothingIsLeft() throws {
        let session = f.session([try f.block("bench-press", sets: 2, logged: 2)])
        #expect(Engine.finishAt(session, gym: f.gym, config: f.config, now: f.start) == f.start)
    }

    // MARK: Moves

    @Test func pushWithBenchTakenMatchesTheWorkedExample() throws {
        let move = try #require(f.moves(try f.push(), .bench, .occupied).first)
        #expect(move.id == "shuffle")
        #expect(move.title == "Do Dumbbell Lateral Raise first")
        #expect(move.session.lifts == ["dumbbell-lateral-raise", "bench-press", "incline-dumbbell-press",
                                       "seated-dumbbell-press", "cable-fly", "cable-pushdown"])
        let marked = f.gym.marking(.bench, .occupied, now: f.start, config: f.config)
        let slots = Engine.timeline(move.session, gym: marked, config: f.config, now: f.start)
        try #require(slots.count == 6)
        #expect(isClose(f.minutes(slots[0].endsAt), 9.1))
        #expect(isClose(f.minutes(slots[1].startsAt), 10.0))
        #expect(isClose(slots[1].waitMinutes, 0.9))
        #expect(isClose(f.minutes(move.finishAt), 58.9))
    }

    @Test func halfDoneLiftSlidesBackWithItsLoggedSets() throws {
        let session = try f.push(benchLogged: 2)
        let move = try f.moves(session, .bench, .occupied).first(.shuffle)
        #expect(move.session.lifts.first != "bench-press")
        #expect(move.session.blocks.first { $0.exercise.id == "bench-press" } == session.blocks[0])
    }

    @Test func halfDoneLiftSwappedBecomesTwoBlocks() throws {
        var session = try f.push(benchLogged: 2)
        session.blocks[0].sets.append(SessionSet(kind: .warmup, targetReps: 10))
        let move = try f.moves(session, .bench, .broken).first(.swap)
        let old = move.session.blocks[0], new = move.session.blocks[1]
        #expect(old.id == session.blocks[0].id)
        #expect(old.exercise.id == "bench-press")
        #expect(old.sets == Array(session.blocks[0].sets.prefix(2)))
        #expect(new.sets.count == 2)
        #expect(new.sets.allSatisfy { $0.logged == nil && $0.targetReps == 10 && $0.kind == .normal })
        #expect(new.swappedFrom?.id == "bench-press")
        #expect(new.exercise.muscle == .chest)
    }

    @Test func swapBeforeAnySetKeepsTheBlock() throws {
        let session = f.session([try f.block("bench-press"), try f.block("cable-pushdown")])
        let move = try f.moves(session, .bench, .queue, catalog: [try f.exercise("pec-deck-fly")]).first(.swap)
        #expect(move.session.blocks.map(\.id) == session.blocks.map(\.id))
        #expect(move.session.lifts == ["pec-deck-fly", "cable-pushdown"])
        #expect(move.session.blocks[0].restSeconds == 75)
        #expect(move.title == "Swap to Pec Deck Fly")
    }

    @Test func everyLiftOnABusyStationSlidesBack() throws {
        let session = f.session([try f.block("bench-press"), try f.block("hip-thrust"),
                                 try f.block("dumbbell-lateral-raise"), try f.block("cable-curl")])
        let lifts = try f.moves(session, .bench, .occupied).first(.shuffle).session.lifts
        #expect(lifts == ["cable-curl", "dumbbell-lateral-raise", "bench-press", "hip-thrust"])
    }

    @Test func everyLiftOnABrokenStationIsSwappedToADifferentOne() throws {
        let session = f.session([try f.block("cable-pushdown"), try f.block("overhead-cable-extension")])
        let move = try f.moves(session, .cable, .broken).first(.swap)
        #expect(move.session.blocks.map(\.id) == session.blocks.map(\.id))
        #expect(Set(move.session.lifts).count == 2)
        #expect(move.session.blocks.allSatisfy { !$0.exercise.stations.contains(.cable) && $0.exercise.muscle == .triceps })
        #expect(move.dropped.isEmpty)
    }

    @Test func aReplacementIsUsedOnlyOnce() throws {
        var third = try f.block("cable-pushdown")
        third.exercise.id = "rope-pushdown"
        third.exercise.name = "Rope Pushdown"
        let session = f.session([try f.block("cable-pushdown"), try f.block("overhead-cable-extension"), third])
        let move = try f.moves(session, .cable, .broken).first(.swap)
        #expect(Set(move.session.lifts) == ["skull-crusher", "dumbbell-overhead-extension"])
        #expect(move.dropped == ["Rope Pushdown"])
    }

    @Test func aBrokenLiftWithNoReplacementIsNamedAsDropped() throws {
        let session = f.session([try f.block("cable-pushdown"), try f.block("cable-crunch", logged: 1)])
        let move = try f.moves(session, .cable, .broken, catalog: [try f.exercise("skull-crusher")]).first(.swap)
        #expect(Set(move.session.lifts) == ["skull-crusher", "cable-crunch"])
        #expect(move.dropped == ["Cable Crunch"])
        #expect(move.session.allSets.count { $0.logged != nil } == 1)
    }

    @Test(arguments: [Station.dumbbells, .adjustableBench])
    func aLiftIsBlockedByAnyOfItsStations(_ station: Station) throws {
        let session = f.session([try f.block("seated-dumbbell-press"), try f.block("cable-fly")])
        #expect(try f.moves(session, station, .occupied).first(.shuffle).session.lifts
            == ["cable-fly", "seated-dumbbell-press"])
    }

    @Test func withNothingFreeTheLiftThatFreesUpFirstIsNext() throws {
        let session = f.session([try f.block("bench-press"), try f.block("cable-fly"), try f.block("dumbbell-curl")])
        var gym = f.gym
        gym.stations[.bench] = .busy(until: f.at(30))
        gym.stations[.cable] = .busy(until: f.at(20))
        #expect(try f.moves(session, .bench, .occupied, gym: gym).first(.shuffle).session.lifts
            == ["dumbbell-curl", "cable-fly", "bench-press"])
    }

    @Test func aHalfDoneLiftThatMovedBackIsSetUpAgain() throws {
        let session = f.session([try f.block("cable-fly"), try f.block("bench-press", sets: 4, logged: 2)])
        #expect(isClose(f.minutes(Engine.finishAt(session, gym: f.gym, config: f.config, now: f.start)), 7.2 + 7.5))
    }

    // MARK: Fatigue

    /// Work that came before the blocked lift anyway is not a loss. The overlap stops at 1 and the loss at the cap.
    @Test(arguments: [(3, "loses about 3% to fatigue"), (12, "loses about 12% to fatigue")])
    func fatigueCountsOnlyWorkThatMovedAhead(sets: Int, text: String) throws {
        let session = f.session([try f.block("machine-chest-press"), try f.block("bench-press"),
                                 try f.block("incline-barbell-press", sets: sets)])
        var gym = f.gym
        gym.stations[.bench] = .busy(until: f.at(30))
        let move = try f.moves(session, .bench, .occupied, gym: gym).first(.shuffle)
        #expect(move.session.lifts == ["machine-chest-press", "incline-barbell-press", "bench-press"])
        #expect(move.when.contains(text))
    }

    // MARK: Supersets

    func pairFirst() throws -> Session {
        let pair = UUID()
        return f.session([try f.block("bench-press", superset: pair),
                          try f.block("dumbbell-lateral-raise", superset: pair),
                          try f.block("cable-fly"), try f.block("cable-pushdown")])
    }

    @Test func occupiedSupersetMovesTogether() throws {
        let session = try pairFirst()
        let moves = f.moves(session, .bench, .occupied)
        #expect(try moves.first(.shuffle).session.lifts
            == ["cable-pushdown", "cable-fly", "bench-press", "dumbbell-lateral-raise"])
        #expect(!moves.contains { $0.kind == .split })
    }

    @Test func queueSplitsTheSupersetFirst() throws {
        let move = try #require(f.moves(try pairFirst(), .bench, .queue).first)
        #expect(move.id == "split")
        #expect(move.title == "Split the superset")
        #expect(move.session.blocks.allSatisfy { $0.supersetId == nil })
        #expect(move.session.lifts.first == "dumbbell-lateral-raise")
    }

    @Test func aSupersetWithBothHalvesBlockedIsNotSplit() throws {
        let pair = UUID()
        let session = f.session([try f.block("bench-press", superset: pair), try f.block("hip-thrust", superset: pair),
                                 try f.block("cable-fly")])
        #expect(!f.moves(session, .bench, .queue).contains { $0.kind == .split })
    }

    @Test(arguments: [0, 1])
    func brokenChangesOnlyTheBlockedHalf(logged: Int) throws {
        var session = try pairFirst()
        if logged == 1 { session.log(0, 0, at: f.start) }
        let move = try #require(f.moves(session, .bench, .broken).first)
        #expect(move.kind == .swap)
        let pair = move.session.blocks.filter { $0.supersetId == session.blocks[0].supersetId }
        #expect(pair.count == 2 + logged)
        #expect(Array(move.session.blocks.prefix(pair.count)) == pair)
        #expect(pair.last == session.blocks[1])
        #expect(pair[logged].exercise.muscle == .chest)
        #expect(pair[logged].exercise.id != "bench-press")
    }

    @Test func aFinishedHalfNoLongerNeedsItsStation() throws {
        let pair = UUID()
        let session = f.session([try f.block("bench-press", logged: 3, superset: pair),
                                 try f.block("dumbbell-lateral-raise", superset: pair)])
        let moves = f.moves(session, .bench, .broken)
        #expect(moves.map(\.title) == ["Keep the order"])
        #expect(moves.first?.session == session)
    }

    @Test func theLastPairCanBeSplitWhenOccupied() throws {
        let pair = UUID()
        let session = f.session([try f.block("bench-press", superset: pair), try f.block("cable-pushdown", superset: pair)])
        var gym = f.gym
        gym.stations[.bench] = .busy(until: f.at(25))
        #expect(f.moves(session, .bench, .occupied, gym: gym).map(\.kind) == [.swap, .split, .wait, .finish])
    }

    // MARK: Which moves, in which order

    @Test(arguments: [
        (TakenReason.occupied, [MoveKind.swap, .wait, .finish, .swap]),
        (.queue, [.swap, .wait, .finish, .swap]),
        (.broken, [.swap, .finish, .swap, .swap]),
    ])
    func theLastLiftCanBeSwappedOrFinished(_ reason: TakenReason, kinds: [MoveKind]) throws {
        let session = f.session([try f.block("cable-fly", logged: 3), try f.block("bench-press", logged: 1)])
        let moves = f.moves(session, .bench, reason)
        #expect(moves.map(\.kind) == kinds)
        let finish = try moves.first(.finish)
        #expect(finish.title == "Finish here")
        #expect(finish.finishAt == f.start)
        #expect(finish.session.allSets == session.allSets.filter { $0.logged != nil })
    }

    @Test(arguments: [
        (TakenReason.occupied, [MoveKind.shuffle, .wait, .swap, .swap]),
        (.queue, [.swap, .shuffle, .swap, .swap]),
        (.broken, [.swap, .skip, .swap, .swap]),
    ])
    func movesAreRankedByReason(_ reason: TakenReason, kinds: [MoveKind]) throws {
        #expect(f.moves(try f.push(), .bench, reason).map(\.kind) == kinds)
    }

    @Test func skipRemovesTheBrokenLiftOnly() throws {
        let session = try f.push(benchLogged: 1)
        let move = try f.moves(session, .bench, .broken).first(.skip)
        #expect(move.title == "Skip Bench Press today")
        #expect(move.session.lifts == session.lifts)
        #expect(move.session.blocks[0].sets == [session.blocks[0].sets[0]])
        #expect(Array(move.session.blocks.dropFirst()) == Array(session.blocks.dropFirst()))
    }

    @Test(arguments: [TakenReason.occupied, .queue])
    func whenEverythingIsBlockedWaitIsOffered(_ reason: TakenReason) throws {
        var gym = GymView(stations: f.gym.stations.mapValues { _ in .busy(until: f.at(35)) })
        gym.stations[.cable] = .busy(until: f.at(14))
        let session = try f.push()
        let wait = try f.moves(session, .bench, reason, gym: gym).first(.wait)
        #expect(wait.title == "Wait about 14 min")
        #expect(wait.session.lifts == ["cable-fly"] + session.lifts.filter { $0 != "cable-fly" })
    }

    @Test func whenTheFirstLiftFreesUpSoonestWaitKeepsTheOrder() throws {
        let gym = GymView(stations: f.gym.stations.mapValues { _ in .busy(until: f.at(35)) })
        let session = try f.push(benchLogged: 1)
        let wait = try f.moves(session, .bench, .queue, gym: GymView(stations: gym.stations.merging([.bench: .free]) { $1 }))
            .first(.wait)
        #expect(wait.title == "Wait about 20 min")
        #expect(wait.session == session)
    }

    @Test func everythingBrokenWithNoCatalogFinishes() throws {
        let gym = GymView(stations: f.gym.stations.mapValues { _ in .gone })
        #expect(f.moves(try f.push(), .bench, .broken, gym: gym, catalog: []).map(\.kind) == [.finish])
    }

    @Test func aStationNeededMuchLaterKeepsTheOrder() throws {
        let session = try f.push()
        let move = try #require(f.moves(session, .cable, .occupied).first)
        #expect(move.id == "shuffle")
        #expect(move.title == "Keep the order")
        #expect(move.session == session)
    }

    @Test(arguments: TakenReason.allCases)
    func aStationNothingNeedsKeepsTheOrder(_ reason: TakenReason) throws {
        let session = try f.push()
        let moves = f.moves(session, .legPress, reason)
        #expect(moves.map(\.title) == ["Keep the order"])
        #expect(moves.first?.session == session)
    }

    // MARK: Swaps

    @Test func swapNeverGuessesAWeight() throws {
        var session = f.session([try f.block("bench-press")])
        session.blocks[0].sets[0].kind = .warmup
        let moves = f.moves(session, .bench, .broken, lastKg: ["machine-chest-press": 45])
        let known = try #require(moves.first)
        #expect(known.id == "swap:machine-chest-press")
        #expect(known.session.allSets.map(\.targetKg) == [nil, 45, 45])
        let unknown = try #require(moves.first { $0.id == "swap:smith-bench-press" })
        #expect(unknown.session.allSets.allSatisfy { $0.targetKg == nil })
        #expect(unknown.when.contains("Never done before."))
        #expect(!known.when.contains("Never done before."))
    }

    @Test func swapsAreRankedByMovementThenHistoryThenLoad() throws {
        let session = f.session([try f.block("bench-press")])
        let ids = f.moves(session, .bench, .broken, lastKg: ["cable-fly": 20]).filter { $0.kind == .swap }.map(\.id)
        #expect(ids == ["swap:smith-bench-press", "swap:dumbbell-bench-press", "swap:machine-chest-press"])
    }

    @Test func swapsPreferTheSameHelpingMuscles() throws {
        let session = f.session([try f.block("bench-press")])
        let ids = f.moves(session, .bench, .broken, catalog: [try f.exercise("cable-fly"), try f.exercise("chest-dip")])
            .filter { $0.kind == .swap }.map(\.id)
        #expect(ids == ["swap:chest-dip", "swap:cable-fly"])
    }

    @Test func aDropSetStaysBlankAndACompoundRestsLonger() throws {
        var session = f.session([try f.block("cable-fly", sets: 2)])
        session.blocks[0].restSeconds = 75
        session.blocks[0].sets[1].kind = .drop
        let move = try #require(f.moves(session, .cable, .broken, catalog: [try f.exercise("chest-dip")],
                                        lastKg: ["chest-dip": 20]).first)
        #expect(move.session.allSets.map(\.targetKg) == [20, nil])
        #expect(move.session.blocks[0].restSeconds == 150)
        #expect(move.when.hasPrefix("Do Chest Dip now instead of Cable Fly. Same muscle, different movement."))
    }

    @Test func swapsSkipBusyMissingAndPresentLifts() throws {
        var gym = f.gym
        gym.stations[.smith] = nil
        gym.stations[.chestPress] = .busy(until: f.at(3))
        let session = f.session([try f.block("bench-press"), try f.block("push-up", logged: 3)])
        let ids = f.moves(session, .bench, .broken, gym: gym).filter { $0.kind == .swap }.map(\.id)
        #expect(ids.first == "swap:dumbbell-bench-press")
        #expect(Set(ids).isDisjoint(with: ["swap:smith-bench-press", "swap:machine-chest-press", "swap:push-up"]))
    }

    // MARK: Avoid tags and the time limit

    @Test(arguments: TakenReason.allCases)
    func avoidedWorkIsLeftOutAndNamed(_ reason: TakenReason) throws {
        let moves = f.moves(try f.push(avoid: [.verticalPress, .inclinePress]), .bench, reason)
        for move in moves {
            let left = move.session.blocks.filter { !$0.isDone }.map(\.exercise.pattern)
            #expect(!left.contains(.verticalPress) && !left.contains(.inclinePress))
            #expect(move.dropped == ["Incline Dumbbell Press", "Seated Dumbbell Press"])
        }
        #expect(!moves.isEmpty)
    }

    @Test func anAvoidedLiftKeepsItsLoggedSets() throws {
        let session = f.session([try f.block("overhead-press", logged: 1), try f.block("bench-press"), try f.block("cable-fly")],
                                avoid: [.verticalPress])
        let move = try f.moves(session, .bench, .occupied).first(.shuffle)
        #expect(move.session.lifts == ["overhead-press", "cable-fly", "bench-press"])
        #expect(move.session.blocks[0].sets == [session.blocks[0].sets[0]])
    }

    @Test func timeLimitTrimsIsolationFromTheEnd() throws {
        let move = try f.moves(try f.push(limit: 50), .bench, .occupied).first(.shuffle)
        #expect(move.dropped == ["Cable Pushdown", "Cable Fly"])
        #expect(isClose(f.minutes(move.finishAt), 58.9 - 14.4))
        #expect(move.when.contains("Drops Cable Pushdown, Cable Fly."))
    }

    @Test func timeLimitCountsFromTheStartOfTheWorkout() throws {
        var session = try f.push(limit: 80)
        session.startedAt = f.at(-30)
        let move = try f.moves(session, .bench, .occupied).first(.shuffle)
        #expect(move.dropped == ["Cable Pushdown", "Cable Fly"])
    }

    @Test func timeLimitNeverTouchesCompoundOrLoggedWork() throws {
        var session = try f.push(limit: 5)
        session.log(4, 0, at: f.start)
        let move = try f.moves(session, .bench, .occupied).first(.shuffle)
        #expect(Set(move.session.lifts) == ["bench-press", "incline-dumbbell-press", "seated-dumbbell-press",
                                            "dumbbell-lateral-raise"])
        #expect(move.session.allSets.filter { $0.logged != nil } == [session.blocks[4].sets[0]])
        #expect(move.session.allSets.count == 4 + 3 + 3 + 1)
    }

    @Test func aSwapThatWouldBeTrimmedAwayIsNotOffered() throws {
        let session = f.session([try f.block("cable-fly"), try f.block("back-squat")], limit: 5)
        let moves = f.moves(session, .cable, .broken, catalog: [try f.exercise("pec-deck-fly")])
        #expect(moves.map(\.kind) == [.skip])
    }

    /// The limit trims the lifts that would have filled the wait, so bench is all that is left.
    @Test(arguments: [(TakenReason.occupied, "Wait about 10 min"), (.queue, "Wait about 20 min")])
    func whenTheLimitTrimsEveryFillerWaitIsOffered(_ reason: TakenReason, title: String) throws {
        let session = f.session([try f.block("bench-press"), try f.block("cable-fly"), try f.block("cable-pushdown")],
                                limit: 15)
        let moves = f.moves(session, .bench, reason, catalog: [])
        #expect(moves.map(\.title) == [title])
        #expect(moves.first?.session.lifts == ["bench-press"])
    }

    /// Lateral raise fills the wait at first, is cut, and incline press can start right away.
    @Test func whatTheLimitLeavesIsOrderedAgain() throws {
        let session = f.session([try f.block("bench-press"), try f.block("incline-barbell-press"),
                                 try f.block("dumbbell-lateral-raise")], limit: 5)
        #expect(try f.moves(session, .bench, .occupied).first(.shuffle).session.lifts
            == ["incline-barbell-press", "bench-press"])
    }

    @Test func aReplacementTheLimitTrimsIsNotPromised() throws {
        let session = f.session([try f.block("cable-pushdown"), try f.block("overhead-cable-extension")], limit: 10)
        let move = try f.moves(session, .cable, .broken).first(.swap)
        #expect(move.session.blocks.count == 1)
        #expect(move.dropped == ["Overhead Cable Extension"])
        #expect(!move.when.contains("Also"))
    }

    @Test func waitGoesToTheSoonestLiftThatFitsTheLimit() throws {
        let session = f.session([try f.block("cable-fly"), try f.block("back-squat"), try f.block("bench-press")], limit: 5)
        var gym = f.gym
        gym.stations[.squatRack] = .busy(until: f.at(30))
        gym.stations[.bench] = .busy(until: f.at(20))
        let wait = try f.moves(session, .cable, .occupied, gym: gym).first(.wait)
        #expect(wait.title == "Wait about 20 min")
        #expect(wait.session.lifts == ["bench-press", "back-squat"])
    }

    @Test func shuffleSaysWhenTheLimitCutsTheBlockedLift() throws {
        let session = f.session([try f.block("bench-press"), try f.block("cable-fly")], limit: 20)
        var gym = f.gym
        gym.stations[.cable] = .busy(until: f.at(25))
        let move = try #require(f.moves(session, .cable, .occupied, gym: gym).first)
        #expect(move.id == "shuffle")
        #expect(move.kind == .shuffle)
        #expect(move.title == "Leave out Cable Fly")
        #expect(move.when == "Leave out Cable Fly, it no longer fits your time. Finishes 22 minutes earlier than planned.")
        #expect(move.dropped == ["Cable Fly"])
    }

    /// The other work changes places, and the lift that is left out was the first one.
    @Test func leavingOutTheBlockedLiftStillSaysWhatIsNext() throws {
        let session = f.session([try f.block("cable-fly"), try f.block("bench-press"), try f.block("lat-pulldown")], limit: 5)
        var gym = f.gym
        gym.stations[.bench] = .busy(until: f.at(12))
        let move = try f.moves(session, .cable, .occupied, gym: gym).first(.shuffle)
        #expect(move.title == "Leave out Cable Fly")
        #expect(move.when.hasPrefix("Leave out Cable Fly, it no longer fits your time. Do Lat Pulldown now. "))
    }

    /// Not the time limit: the lift also needs a bench that is broken.
    @Test func leavingOutALiftOnABrokenStationGivesThatReason() throws {
        let session = f.session([try f.block("seated-dumbbell-press"), try f.block("cable-fly")])
        var gym = f.gym
        gym.stations[.adjustableBench] = .gone
        let move = try f.moves(session, .dumbbells, .occupied, gym: gym).first(.shuffle)
        #expect(move.title == "Leave out Seated Dumbbell Press")
        #expect(move.when.hasPrefix("Leave out Seated Dumbbell Press, Adjustable bench is broken. Finishes "))
        #expect(!move.when.contains("Drops"))
        #expect(move.dropped == ["Seated Dumbbell Press"])
    }

    @Test func aStationNothingNeedsCutsNoWorkPastTheLimit() throws {
        var session = f.session([try f.block("cable-fly"), try f.block("cable-pushdown")], limit: 30)
        session.startedAt = f.at(-60)
        let moves = f.moves(session, .bench, .occupied)
        #expect(moves.map(\.title) == ["Keep the order"])
        #expect(moves.first?.session == session)
        #expect(moves.first?.dropped == [])
    }

    // MARK: A station already out of order

    @Test func aLiftThatWillBeDroppedDoesNotHideTheSplit() throws {
        var session = try pairFirst()
        session.blocks.insert(try f.block("leg-press", sets: 5), at: 0)
        var gym = f.gym
        gym.stations[.legPress] = .gone
        #expect(f.moves(session, .bench, .queue, gym: gym).first?.kind == .split)
    }

    @Test func aLiftOnAStationThatIsGoneIsDroppedByWaitToo() throws {
        var gym = f.gym
        gym.stations[.cable] = .gone
        let moves = f.moves(try f.push(), .bench, .occupied, gym: gym)
        for move in moves {
            #expect(!move.session.lifts.contains("cable-fly"))
            #expect(move.dropped == ["Cable Fly", "Cable Pushdown"])
        }
        #expect(moves.contains { $0.kind == .wait })
    }

    /// The other half of the pair can still be done.
    @Test(arguments: [MoveKind.shuffle, .wait])
    func onlyTheHalfOnAGoneStationIsDropped(_ kind: MoveKind) throws {
        let pair = UUID()
        let session = f.session([try f.block("bench-press"), try f.block("cable-fly", superset: pair),
                                 try f.block("dumbbell-curl", superset: pair)])
        var gym = f.gym
        gym.stations[.cable] = .gone
        let move = try f.moves(session, .bench, .occupied, gym: gym).first(kind)
        #expect(Set(move.session.lifts) == ["bench-press", "dumbbell-curl"])
        #expect(move.dropped == ["Cable Fly"])
    }

    // MARK: What the options say

    @Test func optionTextsReadAsInTheBrief() throws {
        let moves = f.moves(try f.push(), .bench, .occupied, lastKg: ["smith-bench-press": 70])
        #expect(try moves.first(.shuffle).when == "Do Dumbbell Lateral Raise now and Bench Press in about 10 minutes. "
            + "Finishes 1 minute later than planned. Bench Press loses about 2% to fatigue.")
        #expect(try moves.first(.wait).when
            == "Stand and wait about 10 minutes for Bench. Finishes 10 minutes later than planned.")
        #expect(try moves.first(.wait).title == "Wait about 10 min")
        #expect(try moves.first(.swap).when == "Do Smith Bench Press now instead of Bench Press. "
            + "Same muscle, same movement. Finishes on time.")
    }

    @Test func keepTheOrderSaysHowLongTheWaitIs() throws {
        let session = f.session([try f.block("cable-curl"), try f.block("bench-press")])
        let move = try f.moves(session, .bench, .occupied).first(.shuffle)
        #expect(move.when == "Keep the order and wait about 3 minutes for Bench. Finishes 3 minutes later than planned.")
    }

    @Test func fatigueUnderOnePercentIsLeftOut() throws {
        let session = f.session([try f.block("bench-press"), try f.block("cable-pushdown", sets: 1)])
        let move = try f.moves(session, .bench, .occupied).first(.shuffle)
        #expect(move.session.lifts == ["cable-pushdown", "bench-press"])
        #expect(!move.when.contains("fatigue"))
    }

    @Test func skipSaysHowMuchEarlierItFinishes() throws {
        #expect(try f.moves(try f.push(benchLogged: 2), .bench, .broken).first(.skip).when
            == "Leave out Bench Press today and go on with Incline Dumbbell Press. Finishes 6 minutes earlier than planned.")
    }

    @Test func skipSaysWhenItStartsWithStandingAround() throws {
        let session = f.session([try f.block("bench-press"), try f.block("lat-pulldown")])
        var gym = f.gym
        gym.stations[.latPulldown] = .busy(until: f.at(30))
        let move = try f.moves(session, .bench, .broken, gym: gym).first(.skip)
        #expect(move.when.hasPrefix("Leave out Bench Press today and go on with Lat Pulldown in about 30 minutes. "
            + "You stand and wait about 30 minutes first. "))
    }

    @Test func swapSaysWhenItStartsWithStandingAround() throws {
        let pair = UUID()
        let session = f.session([try f.block("incline-dumbbell-press", superset: pair),
                                 try f.block("dumbbell-lateral-raise", superset: pair)])
        let move = try #require(f.moves(session, .dumbbells, .queue).first)
        #expect(move.when.hasPrefix("Do Incline Barbell Press in about 20 minutes instead of Incline Dumbbell Press. "))
        #expect(move.when.contains(" You stand and wait about 20 minutes first. "))
    }

    // MARK: Station freed

    @Test func freedStationGoesToTheFrontOfWhatIsLeft() throws {
        var session = try f.push(benchLogged: 4)
        session.blocks[3].note = "slow"
        let freed = Engine.stationFreed(.cable, in: session)
        #expect(freed.lifts == ["bench-press", "cable-fly", "incline-dumbbell-press", "seated-dumbbell-press",
                                "dumbbell-lateral-raise", "cable-pushdown"])
        #expect(freed.blocks[1] == session.blocks[3])
    }

    @Test func freedStationWaitsBehindALiftInProgress() throws {
        let freed = Engine.stationFreed(.cable, in: try f.push(benchLogged: 2))
        #expect(freed.lifts.prefix(3) == ["bench-press", "cable-fly", "incline-dumbbell-press"])
    }

    @Test func freedStationNothingNeedsChangesNothing() throws {
        let session = try f.push(benchLogged: 4)
        #expect(Engine.stationFreed(.legPress, in: session) == session)
        #expect(Engine.stationFreed(.bench, in: session) == session)
    }

    // MARK: Undo

    @Test(arguments: TakenReason.allCases)
    func undoWithNothingLoggedRestoresTheOldSession(_ reason: TakenReason) throws {
        let before = try f.push(benchLogged: 2, limit: 40)
        let moves = f.moves(before, .bench, reason)
        #expect(!moves.isEmpty)
        for move in moves { #expect(Engine.undo(move.session, to: before) == before) }
    }

    @Test func undoKeepsASetLoggedAfterAShuffle() throws {
        let before = try f.push()
        var current = try f.moves(before, .bench, .occupied).first(.shuffle).session
        current.log(0, 0, at: f.at(3))
        var expected = before
        expected.log(4, 0, at: f.at(3))
        #expect(Engine.undo(current, to: before) == expected)
    }

    /// The set was done on the new lift, so it must not turn into a set of the old one.
    @Test(arguments: [0, 2])
    func undoKeepsASetLoggedOnASwappedInLift(benchLogged: Int) throws {
        let before = try f.push(benchLogged: benchLogged)
        let move = try f.moves(before, .bench, .broken).first(.swap)
        var current = move.session
        let new = benchLogged == 0 ? 0 : 1
        current.log(new, 0, kg: 70, at: f.at(3))
        let undone = Engine.undo(current, to: before)
        #expect(undone.blocks.count == before.blocks.count + 1)
        #expect(undone.blocks[0].exercise == current.blocks[new].exercise)
        #expect(undone.blocks[0].sets == [current.blocks[new].sets[0]])
        #expect(Array(undone.blocks.dropFirst()) == before.blocks)
        #expect(Set(undone.blocks.map(\.id)).count == undone.blocks.count)
    }

    @Test func undoPutsSwappedInWorkInFrontOfWhatIsLeft() throws {
        let pair = UUID()
        let before = f.session([try f.block("push-up", logged: 3), try f.block("bench-press", superset: pair),
                                try f.block("cable-curl", superset: pair)])
        var current = try f.moves(before, .bench, .broken).first(.swap).session
        current.log(1, 0, at: f.at(3))
        let undone = Engine.undo(current, to: before)
        #expect(undone.lifts == ["push-up", current.lifts[1], "bench-press", "cable-curl"])
        #expect(undone.blocks.map(\.supersetId) == [nil, nil, pair, pair])
    }

    @Test(arguments: [0, 2])
    func aSwappedInLiftHasNoNoteAndUndoBringsTheOldOneBack(benchLogged: Int) throws {
        var before = try f.push(benchLogged: benchLogged)
        before.blocks[0].note = "seat 4"
        let move = try f.moves(before, .bench, .broken).first(.swap)
        #expect(try #require(move.session.blocks.first { $0.swappedFrom != nil }).note == "")
        var current = move.session
        #expect(Engine.undo(current, to: before) == before)
        current.log(benchLogged == 0 ? 0 : 1, 0, at: f.at(3))
        let undone = Engine.undo(current, to: before)
        #expect(undone.blocks.map(\.note) == ["", "seat 4", "", "", "", "", ""])
    }

    @Test func undoKeepsASetAddedToALiftSince() throws {
        let before = try f.push()
        var current = before
        current.blocks[0].sets.append(SessionSet(targetReps: 5, logged: LoggedSet(kg: 90, reps: 5, at: f.at(2))))
        #expect(Engine.undo(current, to: before) == current)
    }

    // MARK: Speed

    @Test func reroutingIsInstant() throws {
        let session = try f.push()
        let clock = ContinuousClock()
        for reason in TakenReason.allCases {
            let times = (0..<101).map { _ in clock.measure { _ = f.moves(session, .bench, reason) } }.sorted()
            print("moves \(reason): median \(times[50])")
            #expect(times[50] < .milliseconds(5))
        }
    }
}
