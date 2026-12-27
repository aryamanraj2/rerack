import Foundation
import Testing
@testable import SessionCore

struct TargetsTests {
    let config: Config

    init() throws {
        config = try load(Config.self, "data/config.json")
    }

    private func block(_ load: Load, _ sets: [SessionSet]) -> Block {
        Block(exercise: Exercise(id: "lift", name: "Lift", muscle: .chest, pattern: .horizontalPress,
                                 stations: [], load: load), sets: sets, restSeconds: 150)
    }

    private func done(_ kg: Double?, _ reps: Int, target: Int = 8, kind: SetKind = .normal) -> SessionSet {
        SessionSet(kind: kind, targetReps: target, targetKg: kg,
                   logged: LoggedSet(kg: kg, reps: reps, at: Date(timeIntervalSince1970: 1_798_200_000)))
    }

    private func todo(_ kg: Double?, kind: SetKind = .normal) -> SessionSet {
        SessionSet(kind: kind, targetReps: 8, targetKg: kg)
    }

    @Test(arguments: [
        (80, .barbell, 6, 75), (80, .barbell, 0, 75), (80, .barbell, 7, 80), (80, .barbell, 8, 80), (80, .barbell, 10, 80),
        (20, .dumbbell, 6, 20), (50, .stack, 6, 45), (20, .barbell, 6, 20),
        // Rounding would go up to 20. A miss never asks for more than was just lifted.
        (19, .kettlebell, 6, 19),
    ] as [(Double, Load, Int, Double)])
    func aMissDropsTheNextSet(kg: Double, load: Load, reps: Int, next: Double) {
        let before = block(load, [done(kg, reps), todo(kg), todo(kg)])
        var expected = before
        expected.sets[1].targetKg = next
        #expect(Targets.afterLogging(before.sets[0].id, in: before, config: config) == expected)
    }

    @Test func theNextSetIsTheNextUnloggedNormalOne() {
        let before = block(.barbell, [todo(80), done(80, 5), done(80, 8), todo(40, kind: .warmup),
                                      todo(60, kind: .drop), todo(80, kind: .failure), todo(80), todo(80)])
        var expected = before
        expected.sets[6].targetKg = 75
        #expect(Targets.afterLogging(before.sets[1].id, in: before, config: config) == expected)
    }

    @Test func theDropStartsFromTheLoggedWeightAndTheSetsOwnTarget() {
        // Planned 80 for 10, did 70 for 8: 66.5 rounds to 67.5.
        var before = block(.barbell, [done(70, 8, target: 10), todo(80)])
        before.sets[0].targetKg = 80
        #expect(Targets.afterLogging(before.sets[0].id, in: before, config: config).sets[1].targetKg == 67.5)
    }

    @Test func theSameWeightAfterRoundingLeavesTheNextSetAlone() {
        let before = block(.dumbbell, [done(20, 6), todo(22.5)])
        #expect(Targets.afterLogging(before.sets[0].id, in: before, config: config) == before)
    }

    @Test func theMissRuleReadsTheConfig() {
        var strict = config
        strict.targetMiss.reps = 1
        strict.targetMiss.drop = 0.1
        let before = block(.barbell, [done(80, 7), todo(80)])
        #expect(Targets.afterLogging(before.sets[0].id, in: before, config: strict).sets[1].targetKg == 72.5)
    }

    @Test(arguments: [70, 75] as [Double])
    func aNextSetAlreadyAsLightIsLeftAlone(planned: Double) {
        let before = block(.barbell, [done(80, 6), todo(planned), todo(80)])
        #expect(Targets.afterLogging(before.sets[0].id, in: before, config: config) == before)
    }

    @Test func aMissNeverGoesDownToNothing() {
        let raise = block(.dumbbell, [done(1, 5), todo(1)])
        #expect(Targets.afterLogging(raise.sets[0].id, in: raise, config: config) == raise)
        let blank = block(.dumbbell, [done(1, 5), todo(nil)])
        #expect(Targets.afterLogging(blank.sets[0].id, in: blank, config: config) == blank)
    }

    @Test func bodyweightCanDropToNoAddedWeight() {
        let before = block(.bodyweight, [done(1, 5), todo(1)])
        #expect(Targets.afterLogging(before.sets[0].id, in: before, config: config).sets[1].targetKg == 0)
    }

    @Test func aBlankNextWeightIsFilledIn() {
        let before = block(.barbell, [done(80, 6), todo(nil)])
        #expect(Targets.afterLogging(before.sets[0].id, in: before, config: config).sets[1].targetKg == 75)
    }

    @Test(arguments: [SetKind.warmup, .drop, .failure])
    func otherKindsNeverTriggerIt(kind: SetKind) {
        let before = block(.barbell, [done(80, 2, kind: kind), todo(80)])
        #expect(Targets.afterLogging(before.sets[0].id, in: before, config: config) == before)
    }

    @Test func nothingChangesWithoutAWeightASetOrANextSet() {
        let blank = block(.bodyweight, [done(nil, 2), todo(10)])
        #expect(Targets.afterLogging(blank.sets[0].id, in: blank, config: config) == blank)

        let unlogged = block(.barbell, [todo(80), todo(80)])
        #expect(Targets.afterLogging(unlogged.sets[0].id, in: unlogged, config: config) == unlogged)

        let missed = block(.barbell, [done(80, 5), todo(80)])
        #expect(Targets.afterLogging(UUID(), in: missed, config: config) == missed)

        let last = block(.barbell, [done(80, 8), done(80, 5)])
        #expect(Targets.afterLogging(last.sets[1].id, in: last, config: config) == last)
    }

    @Test(arguments: [
        (80, 8, [], false),
        (80, 8, [PastSet(kg: 80, reps: 8)], false),
        (80, 8, [PastSet(kg: 82.5, reps: 9)], false),
        (80, 9, [PastSet(kg: 80, reps: 8)], true),
        (82.5, 8, [PastSet(kg: 80, reps: 8)], true),
        // Heavier for fewer and lighter for more: neither has both.
        (80, 8, [PastSet(kg: 90, reps: 5), PastSet(kg: 60, reps: 15)], true),
        (80, 8, [PastSet(kg: 60, reps: 15), PastSet(kg: 80, reps: 10)], false),
        (100, 0, [PastSet(kg: 80, reps: 8)], false),
        (nil, 12, [PastSet(kg: nil, reps: 10)], true),
        (nil, 10, [PastSet(kg: 0, reps: 10)], false),
        (nil, 10, [PastSet(kg: 5, reps: 10)], false),
        (5, 10, [PastSet(kg: nil, reps: 10)], true),
    ] as [(Double?, Int, [PastSet], Bool)])
    func recordNeedsNoEarlierSetWithBoth(kg: Double?, reps: Int, history: [PastSet], expected: Bool) {
        #expect(Targets.isRecord(kg: kg, reps: reps, history: history) == expected)
    }

    @Test(arguments: [
        (3, [PastSet(kg: 80, reps: 8), PastSet(kg: 75, reps: 9)],
         [PastSet(kg: 80, reps: 8), PastSet(kg: 75, reps: 9), PastSet(kg: 75, reps: 9)]),
        (1, [PastSet(kg: 80, reps: 8), PastSet(kg: 75, reps: 9)], [PastSet(kg: 80, reps: 8)]),
        (2, [PastSet(kg: nil, reps: 12)], [PastSet(kg: nil, reps: 12), PastSet(kg: nil, reps: 12)]),
        (2, [], [PastSet(kg: nil, reps: 10), PastSet(kg: nil, reps: 10)]),
        // No reps last time says nothing about reps, but the weight still counts.
        (2, [PastSet(kg: 80, reps: 0)], [PastSet(kg: 80, reps: 10), PastSet(kg: 80, reps: 10)]),
        (0, [PastSet(kg: 80, reps: 8)], []),
        (-1, [], []),
    ] as [(Int, [PastSet], [PastSet])])
    func prefillCopiesLastTimeByPosition(count: Int, lastTime: [PastSet], expected: [PastSet]) {
        let sets = Targets.prefill(count: count, reps: 10, lastTime: lastTime)
        #expect(sets.map { PastSet(kg: $0.targetKg, reps: $0.targetReps) } == expected)
        #expect(sets.allSatisfy { $0.kind == .normal && $0.logged == nil })
    }
}
