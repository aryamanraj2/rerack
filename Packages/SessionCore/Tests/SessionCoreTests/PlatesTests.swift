import Foundation
import Testing
@testable import SessionCore

struct PlatesTests {
    let plates: [Double]

    init() throws {
        plates = try load(Config.self, "data/config.json").platesKg
    }

    @Test(arguments: [
        (20, []), (22.5, [1.25]), (60, [20]), (65, [20, 2.5]), (100, [25, 15]), (142.5, [25, 25, 10, 1.25]),
    ] as [(Double, [Double])])
    func perSideIsHeaviestFirst(total: Double, expected: [Double]) {
        #expect(Plates.perSide(total: total, barKg: 20, plates: plates) == expected)
    }

    @Test(arguments: [17.5, 0, -20, 21, 61.1, .nan, .infinity])
    func impossibleTotalsAreNil(total: Double) {
        #expect(Plates.perSide(total: total, barKg: 20, plates: plates) == nil)
        #expect(Plates.change(on: [20], to: total, barKg: 20, plates: plates) == nil)
    }

    @Test(arguments: [1002.5, 1_000_000, 1e17])
    func perSideStopsAtAThousandKilos(total: Double) {
        #expect(Plates.perSide(total: 1000, barKg: 20, plates: plates) != nil)
        #expect(Plates.perSide(total: total, barKg: 20, plates: plates) == nil)
    }

    @Test(arguments: [1002.5, 1_000_000, 1e17])
    func changeStopsAtAThousandKilos(total: Double) {
        #expect(Plates.change(on: [25], to: 1000, barKg: 20, plates: plates) != nil)
        #expect(Plates.change(on: [25], to: total, barKg: 20, plates: plates) == nil)
    }

    @Test func otherBarsWork() {
        #expect(Plates.perSide(total: 30, barKg: 10, plates: plates) == [10])
        #expect(Plates.perSide(total: 40, barKg: 0, plates: plates) == [20])
    }

    @Test func plateListOrderDoesNotMatterAndZeroIsIgnored() {
        #expect(Plates.perSide(total: 65, barKg: 20, plates: [0, 2.5, 20]) == [20, 2.5])
    }

    @Test(arguments: Array(stride(from: 20.0, through: 220, by: 2.5)))
    func perSideAddsBackUp(total: Double) throws {
        let side = try #require(Plates.perSide(total: total, barKg: 20, plates: plates))
        #expect(20 + 2 * side.reduce(0, +) == total)
        #expect(side == side.sorted(by: >))
    }

    @Test(arguments: [
        ([20], 65, [2.5], [], [20, 2.5]),
        ([25, 5], 100, [10], [], [25, 10, 5]),
        ([25, 5], 70, [], [5], [25]),
        ([25], 60, [20], [25], [20]),
        ([20, 2.5], 65, [], [], [20, 2.5]),
        ([20, 5], 20, [], [20, 5], []),
        ([], 65, [20, 2.5], [], [20, 2.5]),
        // Order on the bar does not change the answer.
        ([5, 25], 100, [10], [], [25, 10, 5]),
        // The plate to take off can sit in the middle.
        ([25, 20, 5], 80, [], [20], [25, 5]),
        // Only one of two equal plates comes off.
        ([20, 5, 5], 70, [], [5], [20, 5]),
    ] as [([Double], Double, [Double], [Double], [Double])])
    func changeMovesTheFewestPlates(current: [Double], total: Double, add: [Double], remove: [Double], result: [Double]) {
        #expect(Plates.change(on: current, to: total, barKg: 20, plates: plates)
            == PlateChange(add: add, remove: remove, result: result))
    }

    @Test func equalCountsPickTheFewestKilos() {
        // 30 to 32.5 a side with no 2.5 to add. 7.5 off and 10 on is also two plates, but moves 17.5 kg, not 7.5.
        #expect(Plates.change(on: [20, 7.5, 2.5], to: 85, barKg: 20, plates: [25, 20, 10, 5])
            == PlateChange(add: [5], remove: [2.5], result: [20, 7.5, 5]))
        // Three plates either way: 15 off for 12.5 and 7.5 moves 35 kg, both 10s off for a 25 moves 45.
        #expect(Plates.change(on: [15, 10, 10], to: 100, barKg: 20, plates: [25, 12.5, 7.5])
            == PlateChange(add: [12.5, 7.5], remove: [15], result: [12.5, 10, 10, 7.5]))
    }

    @Test func randomChangesAddUpAndNeverBeatAFreshLoad() throws {
        var random = Seeded(state: 42)
        for _ in 0..<500 {
            let from = 20 + 2.5 * Double(Int.random(in: 0...80, using: &random))
            let to = 20 + 2.5 * Double(Int.random(in: 0...80, using: &random))
            let current = try #require(Plates.perSide(total: from, barKg: 20, plates: plates))
            let fresh = try #require(Plates.perSide(total: to, barKg: 20, plates: plates))
            let change = try #require(Plates.change(on: current, to: to, barKg: 20, plates: plates))

            #expect(20 + 2 * change.result.reduce(0, +) == to, "\(from) to \(to)")
            var expected = current
            for plate in change.remove {
                expected.remove(at: try #require(expected.firstIndex(of: plate), "\(from) to \(to)"))
            }
            #expect(change.result == (expected + change.add).sorted(by: >), "\(from) to \(to)")
            #expect(change.add.count + change.remove.count <= current.count + fresh.count, "\(from) to \(to)")
        }
    }

    @Test(arguments: [
        (76, .barbell, 75), (76.25, .barbell, 75), (76.3, .barbell, 77.5), (12, .barbell, 20),
        (11, .ezBar, 10), (3, .ezBar, 10), (41.3, .plateLoaded, 42.5),
        (19, .dumbbell, 20), (47.5, .stack, 45), (47.6, .stack, 50),
        (18, .kettlebell, 16), (1, .bodyweight, 0), (-10, .bodyweight, 0), (13.7, .band, 13.7),
    ] as [(Double, Load, Double)])
    func roundsToWhatTheLoadCanMake(kg: Double, load: Load, expected: Double) {
        #expect(Plates.round(kg, load: load) == expected)
    }

    @Test func aTieSurvivesFloatingPointNoise() {
        #expect(Plates.round(47.5.nextUp, load: .stack) == 45)
        #expect(Plates.round(76.25.nextUp, load: .barbell) == 75)
    }
}

/// SplitMix64, so a failure can be repeated.
private struct Seeded: RandomNumberGenerator {
    var state: UInt64

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
