import Foundation
import Testing
@testable import SessionCore

struct EngineGymViewTests {
    let f: EngineFixture
    init() throws { f = try EngineFixture() }

    func seen(_ station: StationState, workIns: [WorkIn] = []) -> Availability? {
        GymView(state: GymState(gymId: "g", rev: 1, serverTime: f.start, members: [], stations: [station],
                                workIns: workIns), me: "me", now: f.start, config: f.config).stations[station.station]
    }

    func use(_ member: String, until minutes: Double) -> StationUse {
        StationUse(memberId: member, exerciseName: "Bench Press", setsLeft: 2, freeAt: f.at(minutes))
    }

    @Test func oneOfTwoInUseIsFree() {
        #expect(seen(StationState(station: .bench, count: 2, free: 1, users: [use("a", until: 9)])) == .free)
    }

    @Test func myOwnUseIsFreeToMe() {
        #expect(seen(StationState(station: .bench, count: 1, free: 0, freeAt: f.at(9),
                                  users: [use("me", until: 9)])) == .free)
    }

    @Test func sharingAStationMakesItFreeToMe() {
        let shared = WorkIn(id: "w", station: .bench, partners: [
            WorkInPartner(memberId: "a", kg: 60, load: .barbell), WorkInPartner(memberId: "me", kg: 80, load: .barbell),
        ], turn: "a")
        let bench = StationState(station: .bench, count: 1, free: 0, freeAt: f.at(9), users: [use("a", until: 9)])
        #expect(seen(bench, workIns: [shared]) == .free)
        #expect(seen(bench) == .busy(until: f.at(9)))
    }

    @Test func heldForMeIsFree() {
        #expect(seen(StationState(station: .bench, count: 1, free: 0, heldFor: "me", heldUntil: f.at(1))) == .free)
    }

    @Test func heldForSomeoneElseTakesOneUnit() {
        #expect(seen(StationState(station: .bench, count: 1, free: 1, heldFor: "a", heldUntil: f.at(2)))
            == .busy(until: f.at(2)))
        #expect(seen(StationState(station: .bench, count: 2, free: 2, heldFor: "a", heldUntil: f.at(2))) == .free)
    }

    @Test func theLaterOfHoldAndFreeTimeCounts() {
        #expect(seen(StationState(station: .bench, count: 1, free: 0, freeAt: f.at(7), heldFor: "a",
                                  heldUntil: f.at(1))) == .busy(until: f.at(7)))
        #expect(seen(StationState(station: .bench, count: 1, free: 0, freeAt: f.at(1), heldFor: "a",
                                  heldUntil: f.at(2))) == .busy(until: f.at(2)))
    }

    @Test func pastFreeTimeMeansOneMoreMinute() {
        #expect(seen(StationState(station: .bench, count: 1, free: 0, freeAt: f.at(-3))) == .busy(until: f.at(1)))
    }

    @Test func missingFreeTimeUsesTheOccupiedGuess() {
        #expect(seen(StationState(station: .bench, count: 1, free: 0)) == .busy(until: f.at(10)))
    }

    @Test func brokenIsGoneEvenToItsUser() {
        #expect(seen(StationState(station: .bench, count: 1, free: 0, broken: true, users: [use("me", until: 5)])) == .gone)
    }

    @Test(arguments: [
        (TakenReason.occupied, 4.0, 4.0), (.occupied, 40, 40), (.occupied, -2, 10),
        (.queue, 4, 20), (.queue, 40, 40),
    ])
    func markingWeighsOurGuessAgainstTheLiveTime(_ reason: TakenReason, live: Double, expected: Double) {
        let marked = GymView(stations: [.bench: .busy(until: f.at(live)), .cable: .free])
            .marking(.bench, reason, now: f.start, config: f.config)
        #expect(marked.stations == [.bench: .busy(until: f.at(expected)), .cable: .free])
    }

    @Test(arguments: [(TakenReason.occupied, 10.0), (.queue, 20)])
    func markingAFreeStationUsesOurGuess(_ reason: TakenReason, expected: Double) {
        let marked = f.gym.marking(.bench, reason, now: f.start, config: f.config)
        #expect(marked.stations[.bench] == .busy(until: f.at(expected)))
    }

    @Test func markingBrokenIsGone() {
        #expect(f.gym.marking(.bench, .broken, now: f.start, config: f.config).stations[.bench] == .gone)
    }
}
