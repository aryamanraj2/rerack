import Metal
import SwiftUI

/// The faceplate, the bar and the disc, with everything that turns, rolls or sinks.
final class MachineScene: StagePainter {
    /// What the screen decides. The rest is physics.
    struct Look: Equatable {
        var isDark = false
        /// Kilos in one detent, cast into the disc. A day that is over leaves the iron blank.
        var stepKg: Double? = 2.5
        var platesPerSide: [Double]?
        var rest: Workout.Rest?
        var isCalm = false
        /// Where the disc stands when it is a weight and not a clock.
        var weightAngle = 0.0
    }

    static let bar = (top: 446.0, height: 56.0)
    static let disc = (center: CGPoint(x: 262, y: 716), radius: 226.0)
    static let cap = 0.262 * 226.0
    static let keyRadius = 28.0
    static let undoKey = CGPoint(x: 38, y: 543)
    static let kindKey = CGPoint(x: 37, y: 842)
    static let sleeveStart = 214.0
    /// The ring on the bar that says what the bar is for.
    static let ring = 48.0

    weak var stage: StageView?
    let isOpaque = true
    var clock = { DirectionScreen.now }
    /// A hand, or the glide after it, has taken the disc into another detent. Nothing else may change the weight.
    var onDetent: ((Int) -> Void)?

    private(set) var look = Look()
    private enum Drive { case hand(Double), glide, free, clock }
    private var drive = Drive.free
    /// The disc when no hand is on it. On the clock, what is left of the turn it had before.
    private var turn = Settle(0)
    private var lastDetent = 0
    private var cap = Settle(0), undo = Settle(0), kind = Settle(0), roll = Settle(0)
    private var plates: [PlateOnBar] = []

    private struct PlateOnBar {
        var kg: Double
        var x: Settle
        var leaves = false
    }

    private let gpu = GPU.shared
    private lazy var stillPass = gpu?.pipeline("fullscreenVertex", "machineStill", format: .rg16Float)
    private lazy var livePass = gpu?.pipeline("fullscreenVertex", "machineFragment")
    private var still: MTLTexture?
    private var stillKey: [Float] = []
    /// The letters in the metal, one picture for each step in kilos.
    private var casts: [Double?: MTLTexture] = [:]

    // MARK: what the screen tells it

    func show(_ next: Look, at time: Double) {
        let before = look, was = angle(at: time)
        look = next
        if next.rest != before.rest {
            restChanged(from: before.rest, was: was, at: time)
        } else if next.weightAngle != before.weightAngle {
            weightChanged(was: was, at: time)
        }
        if next.platesPerSide != before.platesPerSide { load(next.platesPerSide, animated: before.platesPerSide != nil && !next.isCalm, at: time) }
    }

    /// The hand is on the disc. Returns the angle it caught it at.
    func grab(at time: Double) -> Double {
        // With Reduce Motion the disc does not follow the clock, but it still is one to the hand.
        let angle = look.rest != nil && look.isCalm ? clockAngle : angle(at: time)
        drive = .hand(angle)
        return angle
    }

    /// False once the disc has been taken out of the hand, which happens when a rest starts or ends under it.
    @discardableResult func hold(_ angle: Double, at time: Double) -> Bool {
        guard case .hand = drive else { return false }
        drive = .hand(angle)
        report(angle)
        stage?.wake()
        return true
    }

    func letGo(to target: Double, velocity: Double, at time: Double) {
        guard case .hand(let angle) = drive else { return }
        turn.jump(to: angle)
        turn.go(to: target, in: look.isCalm ? 0.01 : 0.42, at: time, velocity: velocity)
        drive = .glide
        stage?.wake()
    }

    func returnToClock(at time: Double) {
        guard case .hand(let angle) = drive else { return }
        guard look.rest != nil, !look.isCalm else { return stand(from: angle, in: 0.34, at: time) }
        turn.jump(to: 0)
        drive = .clock
        stage?.wake()
    }

    enum Part { case cap, undo, kind }

    func press(_ part: Part, _ down: Bool, at time: Double) {
        // Down in 90 ms, back in 220. Iron does not bounce.
        let (target, seconds) = (down ? 1.0 : 0, down ? 0.09 : 0.22)
        switch part {
        case .cap: cap.go(to: target, in: seconds, at: time)
        case .undo: undo.go(to: target, in: seconds, at: time)
        case .kind: kind.go(to: target, in: seconds, at: time)
        }
        stage?.wake()
    }

    /// A press that nobody holds, so the way down is still seen on a quick tap.
    func knock(at time: Double) {
        cap.jump(to: 1)
        cap.go(to: 0, in: 0.30, at: time)
        stage?.wake()
    }

    func rollBar(to points: Double, settles: Bool, at time: Double) {
        if settles && !look.isCalm { roll.go(to: points, in: 0.2, at: time) } else { roll.jump(to: points) }
        stage?.wake()
    }

    func rolled(at time: Double) -> Double { roll.value(at: time) }

    // MARK: the disc

    func angle(at time: Double) -> Double {
        switch drive {
        case .hand(let angle): angle
        case .glide, .free: turn.value(at: time)
        case .clock: clockAngle + turn.value(at: time)
        }
    }

    private var clockAngle: Double {
        guard let rest = look.rest else { return 0 }
        return Dial.restAngle(elapsed: rest.elapsed(at: clock()), of: rest.seconds)
    }

    private func restChanged(from old: Workout.Rest?, was: Double, at time: Double) {
        // The hand is moving the clock.
        if case .hand = drive, old != nil, look.rest != nil { return }
        guard look.rest != nil, !look.isCalm else { return stand(from: was, in: 0.5, at: time) }
        // The line takes the short way to its new place, and the clock runs underneath from the first frame.
        drive = .clock
        turn.jump(to: remainder(was - clockAngle, 2 * .pi))
        turn.go(to: 0, in: 0.5, at: time)
    }

    private func weightChanged(was: Double, at time: Double) {
        switch drive {
        case .hand, .clock: return
        case .glide where Self.detent(look.weightAngle) == lastDetent: return
        case .glide, .free: stand(from: was, in: 0.34, at: time)
        }
    }

    /// Brings the disc to the weight the short way round, and tells nobody.
    private func stand(from angle: Double, in seconds: Double, at time: Double) {
        let target = look.weightAngle
        drive = .free
        lastDetent = Self.detent(target)
        let speed = turn.velocity(at: time)
        turn.jump(to: target + remainder(angle - target, 2 * .pi))
        if look.isCalm { turn.jump(to: target) } else { turn.go(to: target, in: seconds, at: time, velocity: speed) }
        stage?.wake()
    }

    private static func detent(_ angle: Double) -> Int { Int((angle / Dial.detent).rounded()) }

    /// One frame on. While the disc glides out of a flick, every detent it passes counts.
    func advance(at time: Double) {
        if case .glide = drive { report(angle(at: time)) }
    }

    private func report(_ angle: Double) {
        guard look.rest == nil else { return }
        let detent = Self.detent(angle)
        guard detent != lastDetent else { return }
        lastDetent = detent
        onDetent?(detent)
    }

    // MARK: the plates on the bar

    private func load(_ kilos: [Double]?, animated: Bool, at time: Double) {
        let wanted = kilos ?? []
        let places = Self.places(wanted)
        // The plates nearest the collar that stay are the same ones as before.
        let kept = zip(plates.filter { !$0.leaves }.map(\.kg), wanted).prefix { $0 == $1 }.count
        var next = Array(plates.filter { !$0.leaves }.prefix(kept))
        for index in kept..<max(plates.filter { !$0.leaves }.count, kept) where animated {
            var plate = plates.filter { !$0.leaves }[index]
            plate.leaves = true
            plate.x.go(to: 460, in: 0.26, at: time)
            next.append(plate)
        }
        for index in kept..<max(wanted.count, kept) {
            var plate = PlateOnBar(kg: wanted[index], x: Settle(animated ? 460 : places[index]))
            if animated { plate.x.go(to: places[index], in: Self.slide(index), at: time) }
            next.append(plate)
        }
        plates = next
        stage?.wake()
    }

    /// Thickness and height in points. The real sizes, squeezed so the smallest is still a plate.
    static func size(_ kg: Double) -> (half: Double, height: Double) {
        switch kg {
        case 25: (15, 63)
        case 20: (13, 63)
        case 15: (11, 55)
        case 10: (10, 47)
        case 5: (9, 38)
        case 2.5: (8, 30)
        default: (7, 24)
        }
    }

    /// How long a plate takes to come on. The ones further out follow.
    static func slide(_ index: Int) -> Double { 0.30 + 0.05 * Double(index) }

    static func places(_ kilos: [Double]) -> [Double] {
        var x = sleeveStart + 15
        return kilos.map { kg in
            let half = size(kg).half
            x += half * 2 + 1
            return x - half
        }
    }

    // MARK: drawing

    func pace(at time: Double) -> Float? {
        let quick = [turn, cap, undo, kind, roll].contains { $0.isMoving(at: time) } || plates.contains { $0.x.isMoving(at: time) }
        if quick { return 120 }
        // The hand wakes the disc itself.
        if case .hand = drive { return nil }
        if Tilt.shared.swings { return 60 }
        if case .clock = drive, let rest = look.rest, rest.left(at: clock()) > 0 { return 30 }
        return nil
    }

    func paint(_ commands: MTLCommandBuffer, into target: MTLTexture, scale: Double, at time: Double) {
        guard let livePass, let stillPass else { return }
        Tilt.shared.swing(at: time)
        plates.removeAll { $0.leaves && !$0.x.isMoving(at: time) }
        advance(at: time)
        let angle = angle(at: time)

        var uniforms = self.uniforms(size: CGSize(width: Double(target.width) / scale, height: Double(target.height) / scale), scale: scale, at: time)
        renewCast()
        renewStill(commands, pass: stillPass, uniforms: uniforms, like: target)

        uniforms[1].w = Float(shown(angle))
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = target
        pass.colorAttachments[0].loadAction = .dontCare
        guard let encoder = commands.makeRenderCommandEncoder(descriptor: pass) else { return }
        encoder.setRenderPipelineState(livePass)
        encoder.setFragmentBytes(uniforms, length: uniforms.count * 16, index: 0)
        encoder.setFragmentTexture(casts[look.stepKg], index: 0)
        encoder.setFragmentTexture(still, index: 1)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        encoder.endEncoding()
    }

    /// The disc sticks a little in each detent, so the eye sees the click the finger feels.
    private func shown(_ angle: Double) -> Double {
        guard look.rest == nil else { return angle }
        let phase = 2 * Double.pi * angle / Dial.detent
        return angle - 0.55 * sin(phase) * Dial.detent / (2 * .pi)
    }

    private func uniforms(size: CGSize, scale: Double, at time: Double) -> [SIMD4<Float>] {
        func four(_ a: Double, _ b: Double, _ c: Double, _ d: Double) -> SIMD4<Float> { [Float(a), Float(b), Float(c), Float(d)] }
        let tilt = Tilt.shared.value
        let standing = plates.map { four($0.x.value(at: time), Self.size($0.kg).half, Self.size($0.kg).height, 0) }.prefix(8)
        return [
            four(size.width, size.height, scale, look.isDark ? 1 : 0),
            four(Self.disc.center.x, Self.disc.center.y, Self.disc.radius, 0),
            four(Self.bar.top, Self.bar.height, roll.value(at: time), Double(Dial.detentsPerTurn)),
            [tilt.x, tilt.y, Float(cap.value(at: time)), 0],
            four(Self.undoKey.x, Self.undoKey.y, Self.keyRadius, undo.value(at: time)),
            four(Self.kindKey.x, Self.kindKey.y, Self.keyRadius, kind.value(at: time)),
            four(look.platesPerSide == nil ? 0 : Self.sleeveStart, Double(standing.count), Self.ring, 0),
        ] + standing + Array(repeating: .zero, count: 8 - standing.count)
    }

    private func renewStill(_ commands: MTLCommandBuffer, pass: MTLRenderPipelineState, uniforms: [SIMD4<Float>], like target: MTLTexture) {
        var key = uniforms.flatMap { [$0.x, $0.y, $0.z, $0.w] }
        key[14] = 0 // The cap belongs to the disc.
        if still?.width != target.width || still?.height != target.height {
            still = gpu?.texture(.rg16Float, width: target.width, height: target.height, usage: [.shaderRead, .renderTarget])
            stillKey = []
        }
        guard key != stillKey, let still else { return }
        // Rolling the bar only redraws the bar.
        let onlyBar = stillKey.count == key.count && key.indices.allSatisfy { $0 == 10 || $0 >= 25 || key[$0] == stillKey[$0] }
        stillKey = key
        let descriptor = MTLRenderPassDescriptor()
        descriptor.colorAttachments[0].texture = still
        descriptor.colorAttachments[0].loadAction = onlyBar ? .load : .dontCare
        guard let encoder = commands.makeRenderCommandEncoder(descriptor: descriptor) else { return }
        if onlyBar {
            let scale = Double(uniforms[0].z)
            // The largest plate and its shadow stand well above and below the bar.
            let top = Int((Self.bar.top - 50) * scale), height = Int((Self.bar.height + 110) * scale)
            encoder.setScissorRect(MTLScissorRect(x: 0, y: top, width: target.width, height: min(height, target.height - top)))
        }
        encoder.setRenderPipelineState(pass)
        encoder.setFragmentBytes(uniforms, length: uniforms.count * 16, index: 0)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        encoder.endEncoding()
    }

    private func renewCast() {
        guard casts[look.stepKg] == nil else { return }
        let side = 1356.0
        casts[look.stepKg] = Relief.texture(side: Int(side),
                              red: look.stepKg.map { [.init(text: Say.kg($0), font: MachineType.fixed(side * 0.18), y: 0.745),
                                                      .init(text: "kg", font: MachineType.fixed(side * 0.075), y: 0.865)] } ?? [], soft: 5,
                              green: look.stepKg == nil ? [] : [.init(text: "log", font: MachineType.fixed(side * 0.29), y: 0.475)])
    }
}

extension MachineScene.Look {
    init(_ workout: Workout, isDark: Bool, isCalm: Bool) {
        let load = workout.current?.exercise.load ?? .dumbbell
        self.init(isDark: isDark, stepKg: workout.isFinished ? nil : load.stepKg,
                  platesPerSide: load.usesPlates ? Sample.platesPerSide(kg: workout.kg, bar: load.barKg) : nil,
                  rest: workout.rest, isCalm: isCalm, weightAngle: Dial(workout).turn(to: workout.kg))
    }
}

enum MachineType {
    static let name = "ArchivoWide-SemiBold"

    static func label(_ size: Double, _ style: Font.TextStyle = .body) -> Font { .custom(name, size: size, relativeTo: style) }

    /// Cast into metal, so it does not grow with the text size.
    static func fixed(_ size: Double) -> UIFont { UIFont(name: name, size: size) ?? .systemFont(ofSize: size, weight: .semibold) }
}
