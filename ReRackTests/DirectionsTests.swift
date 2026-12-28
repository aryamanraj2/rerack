import Foundation
import SessionCore
import Testing
@testable import ReRack

private let frame = 1.0 / 60

@MainActor
struct DialTests {
    private let dumbbell = Dial(home: 30, step: 2.5, lowest: 0)

    @Test(arguments: [(0, 30.0), (1, 32.5), (-1, 27.5), (4, 40), (30, 105), (75, 217.5), (-12, 0)])
    func oneDetentIsOneStepBothWaysAndAcrossTurns(detents: Int, kg: Double) {
        #expect(dumbbell.kg(at: Double(detents) * Dial.detent) == kg)
    }

    @Test func theNearestDetentWins() {
        #expect(dumbbell.kg(at: 0.49 * Dial.detent) == 30)
        #expect(dumbbell.kg(at: 0.51 * Dial.detent) == 32.5)
        #expect(dumbbell.kg(at: -0.51 * Dial.detent) == 27.5)
    }

    @Test(arguments: [-13.0, -40, -400])
    func neverBelowZero(detents: Double) {
        #expect(dumbbell.kg(at: detents * Dial.detent) == 0)
        #expect(Dial(home: 10, step: 4, lowest: 0).kg(at: detents * Dial.detent) == 0)
    }

    @Test func aBarbellNeverGoesBelowItsBar() {
        #expect(Dial(home: 80, step: 2.5, lowest: 20).kg(at: -400 * Dial.detent) == 20)
    }

    @Test(arguments: [0.0, 27.5, 30, 142.5])
    func theAngleOfAWeightGivesTheWeightBack(kg: Double) {
        #expect(dumbbell.kg(at: dumbbell.turn(to: kg)) == kg)
    }

    @Test func aFlickStopsOnADetent() {
        for velocity in [-30.0, -3, 0.4, 7, 22] {
            let end = dumbbell.rest(from: 0.3, velocity: velocity)
            let detents = end / Dial.detent
            #expect(abs(detents - detents.rounded()) < 1e-9)
            #expect(end >= dumbbell.turn(to: 0) - 1e-9)
        }
        #expect(dumbbell.rest(from: 0, velocity: 22) > dumbbell.rest(from: 0, velocity: 7))
    }
}

@MainActor
struct RestTests {
    @Test(arguments: [75.0, 150])
    func theLineGoesRoundOnceAndArrivesWithTheEnd(seconds: Double) {
        let turn = 2 * Double.pi
        let perFrame = turn / seconds * frame
        #expect(Dial.restAngle(elapsed: 0, of: seconds) == 0)
        #expect(Dial.restAngle(elapsed: seconds / 2, of: seconds) == turn / 2)
        #expect(Dial.restAngle(elapsed: seconds - 2 * frame, of: seconds) < turn - perFrame)
        #expect(abs(Dial.restAngle(elapsed: seconds, of: seconds) - turn) < perFrame)
        #expect(Dial.restAngle(elapsed: seconds + 40, of: seconds) == turn)
    }

    @Test(arguments: [75.0, 150], [450, 600, 640])
    func theLastGrainLandsWithTheEnd(seconds: Double, grains: Int) {
        let landings = (0..<grains).map { Hourglass.landing($0, of: grains, over: seconds) }
        #expect(abs((landings.last ?? 0) - seconds) < frame)
        #expect(landings.max() == landings.last)
        #expect(zip(landings, landings.dropFirst()).allSatisfy(<))
        #expect(landings[0] > 0)
    }
}

@MainActor
struct HeapTests {
    @Test func theSampleStartsAt3000AndEndsAt8190() {
        #expect(Sample.session().kilosMoved == 3000)
        #expect(Sample.finished().kilosMoved == 8190)
    }

    @Test(arguments: [0, 3000, 8190])
    func theHeapHoldsOneGrainForEachKilo(kilos: Int) {
        var heap = Heap(columns: 168)
        heap.drop(kilos, seed: 7)
        #expect(heap.grains.count == kilos)
        #expect(Set(heap.grains).count == kilos)
        #expect(heap.heights.reduce(0, +) == kilos)
    }

    @Test func aGrainThatHasLandedStaysWhereItIs() {
        var heap = Heap(columns: 168)
        heap.drop(3000, seed: 7)
        let before = heap.grains
        heap.drop(600, seed: 8)
        #expect(Array(heap.grains.prefix(3000)) == before)
        #expect(heap.grains.count == 3600)
    }

    @Test func noSlopeIsSteeperThanSandAllows() {
        var heap = Heap(columns: 168)
        heap.drop(8190, seed: 7)
        let steps = zip(heap.heights, heap.heights.dropFirst()).map { abs($0 - $1) }
        #expect((steps.max() ?? 0) <= Heap.steepest)
    }
}

@MainActor
struct SampleTests {
    @Test func thePlanEndsAt742BeforeAndAfterTheReroute() {
        var workout = Workout()
        #expect(workout.finishAt == Sample.at(19, 42))
        #expect(workout.lift("seated-dumbbell-press")?.startsAt == Sample.at(19, 8))
        workout.reroute(at: Sample.now)
        #expect(workout.finishAt == Sample.at(19, 42))
        #expect(workout.lift("dumbbell-lateral-raise")?.startsAt == Sample.at(19, 8))
        workout.reroute(at: Sample.now)
        #expect(workout.lift("seated-dumbbell-press")?.startsAt == Sample.at(19, 8))
    }

    @Test func loggingFillsTheNextSetAndStartsItsRest() {
        var workout = Workout()
        workout.dial(kg: 27.5)
        workout.dial(reps: 9)
        let grains = workout.log(at: Sample.now + 60)
        #expect(grains == 495)
        #expect(workout.current?.sets[1].logged?.kg == 27.5)
        #expect(workout.rest == .init(startedAt: Sample.now + 60, seconds: 150))
        #expect(workout.session.kilosMoved == 3495)
        workout.undo(at: Sample.now)
        #expect(workout.session.kilosMoved == 3000)
    }

    @Test func aWeightYouChangedStaysOnForTheNextSetOfThatLift() {
        var workout = Workout()
        workout.dial(kg: 27.5)
        workout.log(at: Sample.now)
        #expect(workout.kg == 27.5)
        workout.log(at: Sample.now)
        #expect(workout.current?.exercise.id == "seated-dumbbell-press")
        #expect(workout.kg == 22.5)
    }

    @Test func aWarmUpLeavesTheWorkingWeightAlone() {
        var workout = Workout()
        workout.nextKind()
        workout.dial(kg: 15)
        workout.log(at: Sample.now)
        #expect(workout.kg == 30)
    }

    @Test func aFinishedSessionDoesNotRest() {
        let workout = Workout(session: Sample.finished())
        #expect(workout.rest == nil)
        #expect(workout.finishAt == Sample.at(19, 42))
        #expect(workout.session.kilosMoved == 8190)
    }

    @Test(arguments: [(80.0, [25.0, 5]), (20.0, [Double]()), (142.5, [25, 25, 10, 1.25]), (100.0, [25.0, 15])])
    func platesPerSideAreTheFewestThatFit(kg: Double, plates: [Double]) {
        #expect(Sample.platesPerSide(kg: kg, bar: 20) == plates)
    }
}

@MainActor
struct CrumbTests {
    /// A block of ink, 200 by 90 pixels, in a larger mask.
    private let mask: [UInt8] = (0..<(300 * 120)).map { index in
        let (x, y) = (index % 300, index / 300)
        return (40..<240).contains(x) && (15..<105).contains(y) ? 255 : 0
    }

    @Test(arguments: [1, 60, 495, 600, 1350])
    func aNumberIsCutIntoExactlyItsKilos(kilos: Int) {
        let crumbs = Crumbs.cut(mask, width: 300, scale: 3, into: kilos, seed: 3)
        #expect(crumbs.filter { !$0.joins }.count == kilos)
        #expect(crumbs.last?.joins == false)
    }

    @Test func nothingIsCutFromNoInk() {
        #expect(Crumbs.cut([UInt8](repeating: 0, count: 900), width: 30, scale: 3, into: 10, seed: 3).isEmpty)
    }
}

@MainActor
struct UndoTests {
    @Test func aSetLoggedBeforeTheScreenOpenedCanBeUndone() {
        var workout = Workout()
        let before = workout.session.kilosMoved
        #expect(workout.canUndo)
        workout.undo(at: Sample.now)
        #expect(workout.session.kilosMoved == before - 600)
        #expect(workout.setIndex == 0)
        #expect(workout.kg == 30)
        #expect(workout.reps == 10)
    }

    @Test func undoLeavesARerouteAlone() {
        var workout = Workout()
        workout.log(at: Sample.now)
        workout.reroute(at: Sample.now)
        let order = workout.lifts.map(\.name)
        workout.undo(at: Sample.now)
        #expect(workout.lifts.map(\.name) == order)
        #expect(workout.isRerouted)
        #expect(workout.lift("seated-dumbbell-press")?.stationWord(at: Sample.now) == "in use, 10 min left")
    }

    @Test func undoBringsBackTheRestThatWasRunning() {
        var workout = Workout()
        let left = workout.rest?.left(at: Sample.now + 5)
        workout.log(at: Sample.now + 3)
        workout.undo(at: Sample.now + 5)
        #expect(workout.rest?.left(at: Sample.now + 5) == left)
        workout.log(at: Sample.now + 3)
        workout.undo(at: Sample.now + 600)
        #expect(workout.rest == nil)
    }
}

@MainActor
struct WorkoutTests {
    @Test func aRerouteThatChangesTheLiftBringsThatLiftsSet() {
        var workout = Workout()
        workout.log(at: Sample.now)
        workout.log(at: Sample.now)
        #expect(workout.current?.exercise.id == "seated-dumbbell-press")
        workout.reroute(at: Sample.now)
        #expect(workout.current?.exercise.id == "dumbbell-lateral-raise")
        #expect(workout.kg == 10)
        #expect(workout.reps == 15)
    }

    @Test func aRerouteKeepsWhatYouDialledForTheLiftYouAreOn() {
        var workout = Workout()
        workout.dial(kg: 25)
        workout.reroute(at: Sample.now)
        #expect(workout.kg == 25)
    }

    @Test func aDoneLiftIsNotReroutedAgain() {
        var workout = Workout()
        for _ in 0..<5 { workout.log(at: Sample.now) }
        let order = workout.lifts.map(\.name)
        #expect(!workout.canReroute)
        workout.reroute(at: Sample.now)
        #expect(workout.lifts.map(\.name) == order)
    }

    @Test func aStationIsTakenFromTheMomentYouSaySo() {
        var workout = Workout()
        workout.reroute(at: Sample.now + 300)
        #expect(workout.lift("seated-dumbbell-press")?.stationWord(at: Sample.now + 300) == "in use, 10 min left")
        #expect(workout.lift("seated-dumbbell-press")?.stationWord(at: Sample.now + 3000) == "in use")
    }

    @Test func aDropSetIsRestedToo() {
        var workout = Workout()
        workout.nextKind()
        workout.nextKind()
        #expect(workout.kind == .drop)
        workout.log(at: Sample.now + 20)
        #expect(workout.rest?.startedAt == Sample.now + 20)
    }

    @Test func undoNeverPutsOneLiftsWeightOnAnother() {
        var workout = Workout()
        workout.reroute(at: Sample.now)
        for set in 1...3 { workout.log(at: Sample.now + Double(set)) }
        workout.reroute(at: Sample.now)
        workout.undo(at: Sample.now)
        #expect(workout.current?.exercise.id == "seated-dumbbell-press")
        #expect(workout.kg == 22.5)
        #expect(workout.reps == 10)
    }

    @Test func moreRestCanBeLongerThanThePlan() {
        var workout = Workout()
        workout.log(at: Sample.now)
        workout.addRest(15, at: Sample.now)
        #expect(workout.rest?.left(at: Sample.now) == 165)
        workout.addRest(-15, at: Sample.now)
        #expect(workout.rest?.left(at: Sample.now) == 150)
    }

    @Test func aBarbellOnlyTakesWhatThePlatesCanMake() {
        var workout = Workout(session: Sample.benching())
        workout.dial(kg: 81)
        #expect(workout.kg == 80)
        workout.dial(kg: 3)
        #expect(workout.kg == 20)
    }

    @Test func aDumbbellTakesWhatTheScreenCanShow() {
        var workout = Workout()
        workout.dial(kg: 22.68)
        #expect(workout.kg == 22.7)
    }

    @Test func gettingToTheNextLiftStillTakesTime() {
        var workout = Workout()
        for _ in 0..<2 { workout.log(at: Sample.now) }
        let setup = Bundled.config.timing.setupMinutes * 60
        let sets = workout.lifts.filter { !$0.block.isDone }.map { Double($0.block.remainingSets.count) * Workout.setSeconds($0.block.exercise) }
        #expect(workout.finishAt == Sample.now + sets.reduce(0, +) + setup * Double(sets.count))
    }

    @Test func aRecordHasToBeatTheOldOne() {
        var workout = Workout(session: Sample.untouched())
        workout.dial(kg: 20)
        workout.log(at: Sample.now)
        #expect(workout.lifts.first?.hasRecord == false)
        workout.undo(at: Sample.now)
        workout.dial(kg: 80)
        workout.log(at: Sample.now)
        #expect(workout.lifts.first?.hasRecord == true)
    }

    @Test func aWeightIsWrittenWithAPoint() {
        #expect(Say.kg(27.5) == "27.5")
        #expect(Say.kg(141.25) == "141.25")
    }
}

/// The disc and the workout tied together as the screen ties them, at 60 frames a second.
@MainActor
private final class Bench {
    var workout: Workout
    let scene = MachineScene()
    var time = 100.0
    var now = Sample.now
    let isCalm: Bool

    init(_ workout: Workout = Workout(), isCalm: Bool = false) {
        (self.workout, self.isCalm) = (workout, isCalm)
        scene.clock = { [unowned self] in now }
        scene.onDetent = { [unowned self] in self.workout.dial(kg: Dial(self.workout).kg(at: Double($0) * Dial.detent)) }
        show()
    }

    func show() { scene.show(.init(workout, isDark: false, isCalm: isCalm), at: time) }

    func run(_ seconds: Double) {
        for _ in 0..<Int(seconds * 60) {
            time += frame
            now += frame
            scene.advance(at: time)
            show()
        }
    }

    /// Lets the rest go by, and the disc come to a stand.
    func endRest() {
        workout.endRest()
        show()
        run(1)
    }

    func detents() -> Double { scene.angle(at: time) / Dial.detent }
}

@MainActor
struct DiscTests {
    @Test func aRestThatEndsUnderTheThumbDoesNotTurnIntoWeight() {
        let bench = Bench()
        var angle = bench.scene.grab(at: bench.time)
        while angle < 2 * .pi {
            angle += Dial.detent
            #expect(bench.scene.hold(angle, at: bench.time))
            bench.workout.setRest(elapsed: angle / (2 * .pi) * 150, at: bench.now)
            bench.run(0.05)
        }
        bench.workout.endRest()
        bench.show()
        // The thumb is still down and still moving.
        for _ in 0..<10 {
            angle += Dial.detent
            #expect(!bench.scene.hold(angle, at: bench.time))
            bench.run(0.05)
        }
        bench.scene.letGo(to: angle, velocity: 4, at: bench.time)
        bench.run(1)
        #expect(bench.workout.kg == 30)
        #expect(abs(bench.detents()) < 0.01)
    }

    @Test(arguments: [41.0, 22, 47.5, 30, 105])
    func aWeightYouTypeStays(kg: Double) {
        let bench = Bench()
        bench.endRest()
        bench.workout.dial(kg: kg)
        bench.show()
        bench.run(1)
        #expect(bench.workout.kg == kg)
    }

    @Test func quickStepsOnTheNumberAllCount() {
        let bench = Bench()
        bench.endRest()
        for _ in 0..<4 {
            bench.workout.dial(kg: bench.workout.kg + 2.5)
            bench.show()
            bench.run(0.05)
        }
        bench.run(1)
        #expect(bench.workout.kg == 40)
        #expect(abs(bench.detents() - 4) < 0.01)
    }

    @Test func afterARestTheDiscStandsAtTheWeight() {
        let bench = Bench()
        bench.workout.dial(kg: 27.5)
        bench.endRest()
        #expect(abs(bench.detents() + 1) < 0.01)
        let angle = bench.scene.grab(at: bench.time)
        _ = bench.scene.hold(angle + Dial.detent, at: bench.time)
        #expect(bench.workout.kg == 30)
    }

    @Test func aFlickCountsEveryDetentItPasses() {
        let bench = Bench()
        bench.endRest()
        _ = bench.scene.grab(at: bench.time)
        _ = bench.scene.hold(0.1, at: bench.time)
        bench.scene.letGo(to: 5 * Dial.detent, velocity: 6, at: bench.time)
        bench.run(1.5)
        #expect(bench.workout.kg == 42.5)
    }

    @Test(arguments: [true, false])
    func touchingTheDiscDoesNotRestartTheRest(isCalm: Bool) {
        let bench = Bench(isCalm: isCalm)
        bench.run(1)
        let elapsed = bench.workout.rest?.elapsed(at: bench.now) ?? 0
        #expect(abs(bench.scene.grab(at: bench.time) - Dial.restAngle(elapsed: elapsed, of: 150)) < 0.01)
    }

    @Test func theLineTravelsToANewRest() {
        let bench = Bench()
        bench.run(1)
        let before = bench.scene.angle(at: bench.time)
        bench.workout.log(at: bench.now)
        bench.show()
        #expect(abs(remainder(bench.scene.angle(at: bench.time) - before, 2 * .pi)) < 0.05)
        bench.run(1)
        #expect(abs(bench.scene.angle(at: bench.time) - Dial.restAngle(elapsed: 1, of: 150)) < 0.01)
    }

    @Test func platesArriveWhileTheThumbRests() {
        let bench = Bench(Workout(session: Sample.benching()))
        bench.endRest()
        let angle = bench.scene.grab(at: bench.time)
        _ = bench.scene.hold(angle + Dial.detent, at: bench.time)
        bench.show()
        #expect(bench.scene.pace(at: bench.time) != nil)
        bench.run(2)
        #expect(bench.scene.pace(at: bench.time) == nil)
    }
}

@MainActor
struct FeelTests {
    /// Setting up sound means waiting for the system's audio service, which can take seconds. The page must not.
    @Test func soundNeverHoldsUpThePage() {
        let taken = ContinuousClock().measure {
            Feel.shared.prepare()
            Feel.shared.play(.detent, strength: 0)
        }
        #expect(taken < .milliseconds(30))
    }
}

@MainActor
struct DustSceneTests {
    @Test func aSlipOfTheThumbDoesNotFillTheScreen() {
        let scene = DustScene()
        scene.log(number: "999", kilos: 999 * 99 * 2, rest: nil, at: 0)
        scene.log(number: "80", kilos: 640, rest: nil, at: 1)
        #expect(scene.heap.grains.count == 20_000)
    }
}
