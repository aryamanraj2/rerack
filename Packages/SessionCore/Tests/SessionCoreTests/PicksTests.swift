import Foundation
import Testing
@testable import SessionCore

struct PicksTests {
    let catalog: [Exercise]
    let at = Date(timeIntervalSince1970: 1_798_200_000)
    let open = GymView(stations: Dictionary(uniqueKeysWithValues: Station.allCases.map { ($0, .free) }))

    /// Bench is in four of these. The next lift was incline dumbbell twice, overhead press and cable fly once.
    let pushAndPull = [
        ["bench-press", "incline-dumbbell-press", "cable-pushdown"],
        ["lat-pulldown", "barbell-row", "dumbbell-curl"],
        ["bench-press", "incline-dumbbell-press", "dumbbell-lateral-raise", "cable-pushdown"],
        ["bench-press", "overhead-press", "cable-pushdown"],
        ["bench-press", "cable-fly", "cable-pushdown"],
    ]

    init() throws {
        catalog = try load([Exercise].self, "data/exercises.json")
    }

    private func lift(_ id: String) throws -> Exercise {
        try #require(catalog.first { $0.id == id })
    }

    private func session(logged: [String] = [], planned: [String] = [], avoid: [AvoidTag] = []) throws -> Session {
        let set = SessionSet(targetReps: 8, logged: LoggedSet(kg: 40, reps: 8, at: at))
        return Session(name: "Empty", startedAt: at,
                       blocks: try logged.map { Block(exercise: try lift($0), sets: [set], restSeconds: 90) }
                           + planned.map { Block(exercise: try lift($0), sets: [SessionSet(targetReps: 8)], restSeconds: 90) },
                       avoid: avoid)
    }

    private func next(_ session: Session, gym: GymView? = nil, catalog: [Exercise]? = nil, history: [[String]] = []) -> [Pick] {
        Picks.next(session, gym: gym ?? open, catalog: catalog ?? self.catalog, history: history)
    }

    @Test func emptySessionWithNoHistoryOffersCompoundLifts() throws {
        let picks = next(try session())
        #expect(picks.map(\.id) == ["bench-press", "incline-barbell-press", "chest-dip"])
        #expect(picks.map(\.why) == ["No chest yet", "No chest yet", "No chest yet"])
    }

    @Test func noHistoryOffersWhatTheSessionHalfTrained() throws {
        let picks = next(try session(logged: ["bench-press"]))
        #expect(picks.map(\.id) == ["overhead-press", "dumbbell-lateral-raise", "cable-pushdown"])
        #expect(picks.map(\.why) == ["No shoulders yet", "No shoulders yet", "No triceps yet"])
    }

    @Test func historyRanksWhatUsuallyComesNext() throws {
        // Incline dumbbell: 3 x 2/4 + 2/5 = 1.9. Pushdown: 2 x 4/4 + 4/5 = 2.8.
        // Overhead press: 3 x 1/4 + 2 x 2/4 + 1/5 = 1.95. Lateral raise: 2 x 2/4 + 1/5 = 1.2.
        let picks = next(try session(logged: ["bench-press"]), history: pushAndPull)
        #expect(picks.map(\.id) == ["cable-pushdown", "overhead-press", "incline-dumbbell-press"])
        #expect(picks.map(\.why) == ["No triceps yet", "No shoulders yet", "Usually next"])
    }

    @Test func anEmptySessionUsesHowWorkoutsStart() throws {
        let picks = next(try session(), history: pushAndPull)
        // Bench: 3 x 4/5 + 4/5. Pushdown: 4/5. Pulldown: 3 x 1/5 + 1/5, a tie that catalog order settles.
        #expect(picks.map(\.id) == ["bench-press", "cable-pushdown", "lat-pulldown"])
        #expect(picks.map(\.why) == ["Usually next", "You do this often", "Free now"])
    }

    @Test func aLiftOnlyPlannedDoesNotCountAsTheLastOne() throws {
        let picks = next(try session(logged: ["bench-press"], planned: ["cable-pushdown"]), history: pushAndPull)
        // Incline dumbbell is second only because it follows bench.
        #expect(picks.map(\.id) == ["overhead-press", "incline-dumbbell-press", "dumbbell-lateral-raise"])
    }

    @Test func theLastLoggedLiftIsTheOneThatCounts() throws {
        let picks = next(try session(logged: ["cable-pushdown", "bench-press"]), history: pushAndPull)
        #expect(picks.map(\.id) == ["overhead-press", "incline-dumbbell-press", "dumbbell-lateral-raise"])
    }

    @Test func usuallyNextIsAShareOfTheWorkoutsWithThatLift() throws {
        let history = [["bench-press", "cable-fly"]] + Array(repeating: ["lat-pulldown"], count: 5)
        #expect(next(try session(logged: ["bench-press"]), history: history).first?.id == "cable-fly")
    }

    @Test func aMuscleAlreadyTrainedIsNotOfferedAsMissing() throws {
        let picks = next(try session(logged: ["bench-press", "cable-pushdown"]))
        #expect(picks.map(\.why) == ["No shoulders yet", "No shoulders yet", "Free now"])
    }

    @Test func usuallyNextWeighsMoreThanStillMissing() throws {
        let history = [["bench-press", "incline-dumbbell-press"], ["bench-press", "push-up", "cable-crunch"], ["cable-crunch"]]
        let small = [try lift("cable-crunch"), try lift("incline-dumbbell-press")]
        // Incline: 3 x 1/2 + 1/5 = 1.7. Crunch: 2 x 1/2 + 2/5 = 1.4.
        #expect(next(try session(logged: ["bench-press"]), catalog: small, history: history).map(\.id)
            == ["incline-dumbbell-press", "cable-crunch"])
    }

    @Test func workoutsWithNothingInThemAreNoHistory() throws {
        #expect(next(try session(), history: [[], []]) == next(try session()))
    }

    @Test func onePastWorkoutIsNotAHabit() throws {
        let incline = [try lift("incline-dumbbell-press")]
        let after = next(try session(logged: ["bench-press"]), catalog: incline, history: [["bench-press", "incline-dumbbell-press"]])
        #expect(after.map(\.why) == ["Free now"])
        let first = next(try session(), catalog: incline, history: [["incline-dumbbell-press"]])
        #expect(first.map(\.why) == ["Free now"])
    }

    // The largest part has no true text, so the reason falls to the missing muscle.
    @Test(arguments: [("plank", 20, "No abs yet"), ("hammer-curl", 15, "No biceps yet")])
    func followingOnceInManyIsNotUsual(id: String, workouts: Int, why: String) throws {
        let history = [["bench-press", id]] + Array(repeating: ["bench-press"], count: workouts - 1)
        #expect(next(try session(logged: ["bench-press"]), catalog: [try lift(id)], history: history).map(\.why) == [why])
    }

    @Test(arguments: [(2, 4, "Usually next"), (2, 5, "Free now"), (3, 7, "You do this often")])
    func usuallyNextNeedsAThirdOfTheWorkouts(followed: Int, other: Int, why: String) throws {
        let history = Array(repeating: ["bench-press", "incline-dumbbell-press"], count: followed)
            + Array(repeating: ["bench-press"], count: other)
        let picks = next(try session(logged: ["bench-press"]), catalog: [try lift("incline-dumbbell-press")], history: history)
        #expect(picks.map(\.why) == [why])
    }

    @Test(arguments: [(2, "Free now"), (3, "You do this often")])
    func oftenNeedsThreeTimes(times: Int, why: String) throws {
        let history = Array(repeating: ["back-squat", "plank"], count: times)
        #expect(next(try session(), catalog: [try lift("plank")], history: history).map(\.why) == [why])
    }

    @Test func workoutsThatEndedOnTheLastLiftStillCount() throws {
        let history = Array(repeating: ["bench-press", "incline-dumbbell-press"], count: 2)
            + Array(repeating: ["cable-crunch", "bench-press"], count: 5)
        let small = [try lift("incline-dumbbell-press"), try lift("cable-crunch")]
        let picks = next(try session(logged: ["bench-press"]), catalog: small, history: history)
        // Incline: 3 x 2/7 + 2/5 = 1.26. Crunch: 2 x 5/7 + 5/5 = 2.43.
        #expect(picks.map(\.id) == ["cable-crunch", "incline-dumbbell-press"])
        #expect(picks.map(\.why) == ["No abs yet", "Free now"])
    }

    @Test func anyLiftInTheSessionFindsSimilarWorkouts() throws {
        // Only bench, not the pushdown logged last, links this session to the raise.
        let history = [["bench-press", "dumbbell-lateral-raise"]] + Array(repeating: ["back-squat"], count: 4)
        let small = [try lift("back-squat"), try lift("dumbbell-lateral-raise")]
        let picks = next(try session(logged: ["bench-press", "cable-pushdown"]), catalog: small, history: history)
        #expect(picks.map(\.id) == ["dumbbell-lateral-raise", "back-squat"])
        #expect(picks.map(\.why) == ["No shoulders yet", "You do this often"])
    }

    @Test func familiarStopsCountingAtFive() throws {
        let upToFive = Array(repeating: ["plank", "cable-crunch"], count: 5) + Array(repeating: ["plank", "back-squat"], count: 4)
        #expect(next(try session(), catalog: [try lift("back-squat"), try lift("cable-crunch")], history: upToFive)
            .map(\.id) == ["cable-crunch", "back-squat"])

        let history = Array(repeating: ["plank", "cable-crunch"], count: 9) + Array(repeating: ["plank", "back-squat"], count: 5)
        let small = [try lift("back-squat"), try lift("cable-crunch")]
        // Both are capped at 1, so catalog order decides.
        #expect(next(try session(), catalog: small, history: history).map(\.id) == ["back-squat", "cable-crunch"])
    }

    @Test func nothingKnownSaysFreeNow() throws {
        let picks = next(try session(), catalog: [try lift("plank")])
        #expect(picks.map(\.why) == ["Free now"])
    }

    @Test func lookalikesOnlyFillTheGaps() throws {
        let small = [try lift("bench-press"), try lift("machine-chest-press"), try lift("push-up"), try lift("cable-crunch")]
        #expect(next(try session(), catalog: small).map(\.id) == ["bench-press", "cable-crunch", "machine-chest-press"])
        // Same pattern but another muscle is not a lookalike.
        let hinges = [try lift("deadlift"), try lift("romanian-deadlift"), try lift("cable-crunch")]
        #expect(next(try session(), catalog: hinges).map(\.id) == ["deadlift", "romanian-deadlift", "cable-crunch"])
    }

    @Test func pastIdsOutsideTheCatalogAreSkipped() throws {
        let picks = next(try session(logged: ["bench-press"]), history: [["bench-press", "deleted-lift", "cable-pushdown"]])
        #expect(picks.first?.id == "cable-pushdown")
    }

    @Test func avoidedBusyMissingAndDoneLiftsNeverAppear() throws {
        var gym = open
        gym.stations[.cable] = .busy(until: at)
        gym.stations[.dipBars] = .gone
        gym.stations[.pecDeck] = nil
        let avoid = [AvoidTag(pattern: .verticalPress, because: "left shoulder thoda tight hai")]
        let done = try session(logged: ["bench-press"], planned: ["barbell-row"], avoid: avoid)
        var left = catalog
        var seen: Set<String> = []
        // Keep taking the picks away, so every lift that can be offered is seen once.
        while true {
            let picks = next(done, gym: gym, catalog: left, history: pushAndPull)
            if picks.isEmpty { break }
            seen.formUnion(picks.map(\.id))
            left.removeAll { seen.contains($0.id) }
        }
        let banned = catalog.filter {
            $0.pattern == .verticalPress || $0.id == "bench-press" || $0.id == "barbell-row"
                || !Set($0.stations).isDisjoint(with: [.cable, .dipBars, .pecDeck])
        }
        #expect(seen == Set(catalog.map(\.id)).subtracting(banned.map(\.id)))
    }

    @Test func aBusyLiftComesBackWhenItsStationIsFree() throws {
        var gym = open
        gym.stations[.cable] = .busy(until: at)
        let now = try session(logged: ["bench-press"])
        #expect(!next(now, gym: gym, history: pushAndPull).map(\.id).contains("cable-pushdown"))
        #expect(next(now, history: pushAndPull).first?.id == "cable-pushdown")
    }

    @Test func theSameInputGivesTheSamePicks() throws {
        let now = try session(logged: ["bench-press"])
        let first = next(now, history: pushAndPull)
        #expect(first.count == 3)
        for _ in 0..<20 { #expect(next(now, history: pushAndPull) == first) }
    }

    @Test func anEmptyCatalogGivesNothing() throws {
        #expect(next(try session(), catalog: [], history: pushAndPull).isEmpty)
    }
}
