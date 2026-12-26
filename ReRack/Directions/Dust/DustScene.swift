import Metal
import SwiftUI

/// The number, the iron, and every kilo lifted today as one grain.
final class DustScene: StagePainter {
    struct Look: Equatable {
        var isDark = false
        /// The next set's number, as it is written.
        var number = ""
        var rest: Workout.Rest?
        /// What stands in the sand: the plates for one side, or the head of one dumbbell.
        var irons: [IronKind] = []
        var isCalm = false
        var isFinished = false
        var isWarmup = false
        /// A thumb is on the number, so the one it changes comes forward and the falling one waits behind it.
        var isDialling = false
        /// A lift is on its way through the list as dust.
        var isStreaming = false
    }

    struct IronKind: Hashable {
        var kg: Double
        var isPlate: Bool
        /// The one you press carries the word.
        var isFront: Bool
    }

    static let width = 402.0, height = 874.0
    static let numberFrame = CGRect(x: 20, y: 316, width: 362, height: 196)
    static let columns = 168
    static let pitch = width / Double(columns)
    static let rowPitch = pitch * 0.88
    static let ironX = 284.0, wordsEnd = 594.0
    static let rerouteSeconds = 1.0

    weak var stage: StageView?
    /// Sand falls in front of the type.
    let isOpaque = false

    private(set) var look = Look()
    private(set) var heap = Heap(columns: columns)
    private let origin = CACurrentMediaTime()

    private struct Grain {
        var home = SIMD2<Float>.zero
        var slot = SIMD2<Float>.zero
        var leave: Float = -1
        var land: Float = -1
        var size: Float = 0
        var seed: Float = 0
    }
    private struct Speck { var homes: SIMD4<Float>; var sizes: SIMD2<Float>; var seed: Float; var order: Float }

    /// In the order they land. Crumbs that join another come along, but are not kilos.
    private var grains: [Grain] = []
    private var grainBuffer: MTLBuffer?
    private var isGrainBufferOld = true
    /// Grains from here on belong to the set that was logged last.
    private var flight = 0..<0
    private var impact = (time: -10.0, strength: 0.0)
    private var ironPush = Settle(0), printed = Settle(1)
    /// How high each iron stands, the largest first.
    private var ironYs: [Settle] = []

    /// The reroute, 0 for the plan and 1 for the new order.
    private var reroute = Settle(0)
    private var specks: MTLBuffer?
    private var speckCount = 0
    private var word: (from: MTLTexture, to: MTLTexture, fromFrame: CGRect, toFrame: CGRect)?

    private let gpu = GPU.shared
    private lazy var grainPass = gpu?.pipeline("grainVertex", "grainFragment", blends: true)
    private lazy var speckPass = gpu?.pipeline("speckVertex", "speckFragment", blends: true)
    private lazy var nextPass = gpu?.pipeline("sheetVertex", "nextFragment", blends: true)
    private lazy var ironPrintPass = gpu?.pipeline("sheetVertex", "ironPrint", blends: true)
    private lazy var ironPass = gpu?.pipeline("ironVertex", "ironFragment", format: .rg16Float)
    private var nextNumber: MTLTexture?, fallingNumber: MTLTexture?
    private var fallingText = ""
    private var ironPictures: [IronKind: MTLTexture] = [:]

    // MARK: what the screen tells it

    /// Fills the heap with what was lifted before the screen opened. The last set may still be falling.
    func begin(_ workout: Workout, at time: Double) {
        let moved = workout.session.kilosMoved
        guard let rest = workout.rest, let last = workout.lastLogged, !look.isCalm else {
            pour(moved)
            return settleIron(animated: false, at: time)
        }
        let kilos = last.exercise.kilos(kg: last.set.kg ?? 0, reps: last.set.reps)
        pour(moved - kilos)
        let elapsed = rest.elapsed(at: DirectionScreen.now)
        fall(number: DustType.number(last.set.kg ?? 0), kilos: kilos, seconds: rest.seconds, startedAt: time - elapsed)
        printed.jump(to: 0)
        settleIron(animated: false, at: time)
    }

    func show(_ next: Look, at time: Double) {
        let before = look
        look = next
        if next.number != before.number { nextNumber = numberTexture(next.number) }
        if next.rest != before.rest { restChanged(from: before.rest, at: time) }
        if next.irons != before.irons, !ironYs.isEmpty { settleIron(animated: true, at: time) }
        // The grains take over from the words, and give them back, in one and the same frame.
        if next.isStreaming != before.isStreaming { stage?.draw(at: time, withViews: true) }
    }

    /// The set is logged: its number starts to go, and the iron comes down.
    func log(number: String, kilos: Int, rest: Workout.Rest?, at time: Double) {
        landEverything(by: time + 0.45, at: time)
        strike(1, at: time)
        guard !look.isCalm else {
            pour(kilos)
            return settleIron(animated: false, at: time)
        }
        ironPush.jump(to: max(ironPush.value(at: time), 15))
        ironPush.go(to: 0, in: 0.6, at: time)
        printed.jump(to: rest == nil ? 1 : 0)
        fall(number: number, kilos: kilos, seconds: rest?.seconds ?? 1.1, startedAt: time)
        settleIron(animated: true, at: time)
    }

    /// Back to how it was before the last set.
    func rewind(to workout: Workout, at time: Double) {
        grains = []
        heap = Heap(columns: Self.columns)
        flight = 0..<0
        isGrainBufferOld = true
        begin(workout, at: time)
        stage?.wake()
    }

    func press(_ isDown: Bool, at time: Double) {
        ironPush.go(to: isDown && !look.isCalm ? 15 : 0, in: isDown ? 0.10 : 0.35, at: time)
        stage?.wake()
    }

    private func restChanged(from old: Workout.Rest?, at time: Double) {
        guard let rest = look.rest else {
            guard old != nil else { return }
            landEverything(by: time + 0.35, at: time)
            printed.go(to: 1, in: 0.22, at: time)
            return
        }
        // The same rest, moved: what is still up takes the time that is now left.
        guard old != nil, !flight.isEmpty else { return }
        let left = rest.left(at: DirectionScreen.now), now = Float(time - origin)
        guard let end = grains[flight].map(\.land).max(), end > now else { return }
        let stretch = Float(left) / (end - now)
        for index in flight where grains[index].leave > now {
            grains[index].leave = now + (grains[index].leave - now) * stretch
            grains[index].land = max(now + (grains[index].land - now) * stretch, grains[index].leave + 0.3)
        }
        isGrainBufferOld = true
    }

    // MARK: sand

    /// Grains that have been lying there.
    private func pour(_ kilos: Int) {
        let first = heap.grains.count, kilos = room(for: kilos)
        heap.drop(kilos, seed: UInt64(first + 7))
        for index in first..<heap.grains.count { grains.append(Grain(slot: slot(index), seed: Float(index % 4096))) }
        isGrainBufferOld = true
    }

    /// 999 kg times 99 is a slip of the thumb. The heap takes 20,000 kilos, more than two full days, and then no more.
    private func room(for kilos: Int) -> Int { min(kilos, max(20_000 - heap.grains.count, 0)) }

    private func slot(_ index: Int) -> SIMD2<Float> {
        let cell = heap.grains[index]
        var random = SeededRandom(state: UInt64(index))
        let nudge = (random.unit() - 0.5) * 0.7, half = cell.row % 2 == 0 ? 0.25 : 0.75
        return [Float(max((Double(cell.column) + half) * Self.pitch + nudge, 0.1)),
                Float(Self.height - (Double(cell.row) + 0.5) * Self.rowPitch + (random.unit() - 0.5) * 0.5)]
    }

    /// Cuts the number into its kilos and gives each one its moment.
    private func fall(number: String, kilos: Int, seconds: Double, startedAt start: Double) {
        let kilos = room(for: kilos)
        guard kilos > 0 else { return }
        fallingNumber = number == look.number ? nextNumber : numberTexture(number)
        fallingText = number
        let frame = Self.numberFrame, scale = 2.0
        let mask = DustType.numberMask(number, size: frame.size, scale: scale)
        let crumbs = Crumbs.cut(mask, width: Int(frame.width * scale), scale: scale, into: kilos, seed: UInt64(kilos))
        guard !crumbs.isEmpty else { return pour(kilos) }

        let firstCell = heap.grains.count
        var random = SeededRandom(state: UInt64(firstCell))
        // The glass is narrower than the number, so the grains draw in a little on their way down.
        heap.drop(crumbs.filter { !$0.joins }.map { crumb in
            let x = frame.minX + crumb.center.x
            return Int((201 + (x - 201) * 0.62 + (random.unit() - 0.5) * 46) / Self.pitch)
        }, seed: UInt64(firstCell))

        let first = grains.count, begun = start - origin
        var landedSoFar = 0
        for (index, crumb) in crumbs.enumerated() {
            let cell = min(landedSoFar, kilos - 1)
            let end = Hourglass.landing(cell, of: kilos, over: seconds)
            var target = slot(firstCell + cell)
            if crumb.joins { target.x = -target.x } else { landedSoFar += 1 }
            let drop = Double(target.y) - frame.minY - crumb.center.y
            let flightTime = min(sqrt(max(drop, 20) / 560) * (0.92 + 0.16 * random.unit()), end)
            grains.append(Grain(home: [Float(frame.minX + crumb.center.x), Float(frame.minY + crumb.center.y)], slot: target,
                                leave: Float(begun + end - flightTime), land: Float(begun + end), size: Float(crumb.side),
                                seed: Float((first + index) % 4096)))
        }
        flight = first..<grains.count
        isGrainBufferOld = true
        stage?.wake()
    }

    /// Whatever is still up comes down at once.
    private func landEverything(by end: Double, at time: Double) {
        let now = Float(time - origin), last = Float(end - origin)
        for index in flight where grains[index].land > last {
            let share = Float(index - flight.lowerBound) / Float(max(flight.count, 1))
            grains[index].leave = min(grains[index].leave, now + share * (last - now) * 0.4)
            grains[index].land = max(last - (1 - share) * 0.1, grains[index].leave + 0.05)
        }
        isGrainBufferOld = true
        stage?.wake()
    }

    private func strike(_ strength: Double, at time: Double) { impact = (time, look.isCalm ? 0 : strength) }

    /// Top of the sand around `x`, in points from the top of the screen.
    private func sandTop(at x: Double) -> Double {
        let column = min(max(Int(x / Self.pitch), 0), Self.columns - 1)
        let near = heap.heights[max(column - 12, 0)...min(column + 12, Self.columns - 1)]
        return Self.height - Double(near.reduce(0, +)) / Double(near.count) * Self.rowPitch
    }

    /// Each iron stands in the sand with its foot under. As the sand comes up, so does the iron.
    private func settleIron(animated: Bool, at time: Double) {
        let xs = Self.ironPlaces(look.irons), animated = animated && !look.isCalm
        for (index, kind) in look.irons.enumerated() {
            // It never climbs into the words. On a full heap it sinks in deeper instead.
            let radius = Self.radius(kind), y = max(min(Self.height - radius + 6, sandTop(at: xs[index]) - radius * 0.78), Self.wordsEnd + radius)
            if index < ironYs.count, animated {
                ironYs[index].go(to: y, in: 2.4, at: time)
            } else if index < ironYs.count {
                ironYs[index].jump(to: y)
            } else {
                // One more plate is set down from a hand's height.
                ironYs.append(Settle(animated ? y - 40 : y))
                ironYs[index].go(to: y, in: 0.28, at: time)
            }
        }
        ironYs.removeLast(max(ironYs.count - look.irons.count, 0))
    }

    // MARK: the iron

    static func radius(_ iron: IronKind) -> Double {
        guard iron.isPlate else { return 98 + min(iron.kg, 50) * 0.75 }
        return switch iron.kg {
        case 20...: 122
        case 15: 110
        case 10: 94
        case 5: 74
        case 2.5: 58
        default: 46
        }
    }

    /// Largest at the back, each next one further left and in front.
    private static func ironPlaces(_ irons: [IronKind]) -> [Double] {
        var x = ironX
        let places = irons.indices.map { index in
            if index > 0 { x -= radius(irons[index - 1]) * 0.5 + radius(irons[index]) * 0.92 }
            return x
        }
        // Many plates stand closer together, so the last one stays on the page.
        guard let last = irons.last, x < radius(last) + 8 else { return places }
        let squeeze = (ironX - radius(last) - 8) / (ironX - x)
        return places.map { ironX - (ironX - $0) * squeeze }
    }

    private func ironFrames(at time: Double) -> [(kind: IronKind, frame: CGRect)] {
        let xs = Self.ironPlaces(look.irons), push = ironPush.value(at: time)
        return zip(look.irons, ironYs).enumerated().map { index, iron in
            let radius = Self.radius(iron.0), y = iron.1.value(at: time) + push
            return (iron.0, CGRect(x: xs[index] - radius, y: y - radius, width: radius * 2, height: radius * 2))
        }
    }

    private func picture(of kind: IronKind) -> MTLTexture? {
        if let made = ironPictures[kind] { return made }
        let side = Int(Self.radius(kind) * 2 * 3)
        let lines: [Relief.Line] = kind.isPlate
            ? [.init(text: Say.kg(kind.kg), font: DustType.fixed(kind.isFront ? 230 : 300), y: kind.isFront ? 0.79 : 0.235)] + (kind.isFront ? [.init(text: "log", font: DustType.fixed(300), y: 0.225)] : [])
            : [.init(text: "log", font: DustType.fixed(430), y: 0.40), .init(text: DustType.number(kind.kg), font: DustType.fixed(190), y: 0.68)]
        guard let ironPass, let cast = Relief.texture(side: 1024, red: lines, soft: 6), let commands = gpu?.queue.makeCommandBuffer(),
              let target = gpu?.texture(.rg16Float, width: side, height: side, usage: [.shaderRead, .renderTarget]) else { return nil }
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = target
        pass.colorAttachments[0].loadAction = .clear
        guard let encoder = commands.makeRenderCommandEncoder(descriptor: pass) else { return nil }
        var uniforms: [SIMD4<Float>] = [
            [Float(side), Float(side), 0.42, -0.14],
            kind.isPlate ? [0.12, 0.13, 0.10, 0] : [0, 0.20, 0.13, 0],
        ]
        encoder.setRenderPipelineState(ironPass)
        encoder.setFragmentBytes(&uniforms, length: 32, index: 0)
        encoder.setFragmentTexture(cast, index: 0)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        encoder.endEncoding()
        commands.commit()
        // There are seven plates, but a dumbbell for every weight. Only the one in the sand is kept.
        if !kind.isPlate { ironPictures = ironPictures.filter { $0.key.isPlate } }
        ironPictures[kind] = target
        return target
    }

    // MARK: the number and the word

    private func numberTexture(_ number: String) -> MTLTexture? {
        let size = Self.numberFrame.size
        return texture(DustType.numberMask(number, size: size, scale: 3), width: Int(size.width * 3), height: Int(size.height * 3))
    }

    private func texture(_ mask: [UInt8], width: Int, height: Int) -> MTLTexture? {
        guard let texture = gpu?.texture(.r8Unorm, width: width, height: height, usage: .shaderRead) else { return nil }
        texture.replace(region: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0, withBytes: mask, bytesPerRow: width)
        return texture
    }

    struct Picture { var mask: [UInt8]; var width: Int; var height: Int; var frame: CGRect }

    /// The same grains make the row in its old place and in its new one.
    func setWord(from: Picture, to: Picture, grains count: Int) {
        guard let gpu, let first = texture(from.mask, width: from.width, height: from.height),
              let second = texture(to.mask, width: to.width, height: to.height) else { return }
        // Read across, not down, so the dust leaves the way the word was typed.
        func cut(_ picture: Picture, _ seed: UInt64) -> [Crumbs.Crumb] {
            Crumbs.cut(picture.mask, width: picture.width, scale: 3, into: count, seed: seed).sorted { $0.center.x < $1.center.x }
        }
        let old = cut(from, 5), new = cut(to, 6)
        speckCount = max(old.count, new.count)
        guard !old.isEmpty, !new.isEmpty else { return speckCount = 0 }
        let made = (0..<speckCount).map { index in
            let a = old[min(index * old.count / speckCount, old.count - 1)], b = new[min(index * new.count / speckCount, new.count - 1)]
            return Speck(homes: [Float(a.center.x), Float(a.center.y), Float(b.center.x), Float(b.center.y)],
                         sizes: [Float(a.side), Float(b.side)], seed: Float(index), order: Float(index) / Float(speckCount))
        }
        specks = gpu.device.makeBuffer(bytes: made, length: MemoryLayout<Speck>.stride * made.count)
        word = (first, second, from.frame, to.frame)
    }

    func setReroute(_ isOn: Bool, animated: Bool, at time: Double) {
        if animated { reroute.go(to: isOn ? 1 : 0, in: Self.rerouteSeconds, at: time) } else { reroute.jump(to: isOn ? 1 : 0) }
        stage?.wake()
    }

    // MARK: drawing

    func pace(at time: Double) -> Float? {
        let now = time - origin
        if [ironPush, printed, reroute].contains(where: { $0.isMoving(at: time) }) || time - impact.time < 1 { return 120 }
        // The last fraction of a point is not worth a frame.
        if ironYs.contains(where: { abs($0.value(at: time) - $0.to) > 0.2 }) { return 60 }
        guard !flight.isEmpty, let last = grains[flight].last?.land, Double(last) > now - 0.1 else { return nil }
        // Much sand early, a trickle later.
        return Double(last) - now < 1 || now - Double(grains[flight.lowerBound].land) < 4 ? 60 : 30
    }

    func paint(_ commands: MTLCommandBuffer, into target: MTLTexture, scale: Double, at time: Double) {
        guard let grainPass, let nextPass, let ironPrintPass, let speckPass else { return }
        let now = time - origin
        renewGrains()
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = target
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
        guard let encoder = commands.makeRenderCommandEncoder(descriptor: pass) else { return }

        let frame = Self.numberFrame
        let share = look.rest.map { $0.elapsed(at: DirectionScreen.now) / $0.seconds } ?? 1
        let isFalling = look.rest != nil && !look.isCalm
        let front = flight.first { Double(grains[$0].leave) > now }.map { Double(grains[$0].home.y) } ?? frame.maxY + 20
        // The next number shows through where the last one is gone. If it is a different one, the two together would read as
        // neither, so it waits until little is left.
        let isSame = fallingText == look.number, forming = max(share - 0.55, 0) / 0.45
        let resting = isSame ? 0.20 + 0.42 * share : 0.62 * forming
        // A warm-up is only half inked.
        let level = (look.isDialling ? 1 : isFalling ? resting : 0.62 + 0.38 * printed.value(at: time)) * (look.isWarmup ? 0.55 : 1)
        var uniforms: [SIMD4<Float>] = [
            [Float(Double(target.width) / scale), Float(Double(target.height) / scale), Float(scale), look.isDark ? 1 : 0],
            [Float(now), Float(impact.time - origin), Float(Self.ironX), Float(impact.strength)],
            [Float(frame.minX), Float(frame.minY), Float(frame.width), Float(frame.height)],
            [Float(level), Float(isFalling && !look.isDialling ? front - 5 : frame.maxY + 40), 2.35, Float(Self.columns)],
            [look.isDialling ? 1 : 0, 0, 0, 0],
        ]
        encoder.setVertexBytes(&uniforms, length: 80, index: 1)
        encoder.setFragmentBytes(&uniforms, length: 80, index: 1)

        func sheet(_ rect: CGRect, _ texture: MTLTexture?) {
            guard let texture else { return }
            var sheet = Self.four(rect)
            encoder.setVertexBytes(&sheet, length: 16, index: 2)
            encoder.setFragmentBytes(&sheet, length: 16, index: 2)
            encoder.setFragmentTexture(texture, index: 0)
            encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)
        }
        if !look.isFinished {
            encoder.setRenderPipelineState(nextPass)
            sheet(frame, nextNumber)
        }

        var surface = heap.heights.map { Float(Self.height - Double($0) * Self.rowPitch) }
        func sand(_ which: UInt32) {
            guard let grainBuffer, !grains.isEmpty else { return }
            var which = which
            encoder.setRenderPipelineState(grainPass)
            encoder.setVertexBuffer(grainBuffer, offset: 0, index: 0)
            encoder.setVertexBytes(&surface, length: surface.count * 4, index: 2)
            encoder.setVertexBytes(&which, length: 4, index: 3)
            encoder.setFragmentTexture(fallingNumber ?? nextNumber, index: 0)
            encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: grains.count)
        }
        sand(0)
        if !look.isFinished {
            let irons = ironFrames(at: time).map { ($0.frame, picture(of: $0.kind)) }
            encoder.setRenderPipelineState(ironPrintPass)
            for (rect, picture) in irons { sheet(rect, picture) }
        }
        sand(1)

        let progress = reroute.value(at: time)
        if let word, let specks, look.isStreaming {
            var frames: [SIMD4<Float>] = [Self.four(word.fromFrame), Self.four(word.toFrame), [Float(progress), 0, 0, 0]]
            encoder.setRenderPipelineState(speckPass)
            encoder.setVertexBuffer(specks, offset: 0, index: 0)
            encoder.setVertexBytes(&frames, length: 48, index: 2)
            encoder.setFragmentTexture(word.from, index: 0)
            encoder.setFragmentTexture(word.to, index: 1)
            encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: speckCount)
        }
        encoder.endEncoding()
    }

    private static func four(_ rect: CGRect) -> SIMD4<Float> { [Float(rect.minX), Float(rect.minY), Float(rect.width), Float(rect.height)] }

    private func renewGrains() {
        guard isGrainBufferOld, !grains.isEmpty else { return }
        isGrainBufferOld = false
        // A new buffer each time, because the last frame may still be reading the old one.
        grainBuffer = gpu?.device.makeBuffer(bytes: grains, length: MemoryLayout<Grain>.stride * grains.count)
    }
}

enum DustType {
    static let name = "CourierPrime-Bold"

    static func typed(_ size: Double, _ style: Font.TextStyle = .body) -> Font { .custom(name, size: size, relativeTo: style) }
    static func fixed(_ size: Double) -> UIFont { UIFont(name: name, size: size) ?? .monospacedSystemFont(ofSize: size, weight: .bold) }

    /// Half and quarter kilos as the fractions a typewriter has.
    static func number(_ kg: Double) -> String {
        let whole = Int(kg)
        return switch kg - Double(whole) {
        case 0.5: "\(whole)\u{00BD}"
        case 0.25: "\(whole)\u{00BC}"
        case 0.75: "\(whole)\u{00BE}"
        default: Say.kg(kg)
        }
    }

    /// As big as the page allows.
    static func numberMask(_ number: String, size: CGSize, scale: Double) -> [UInt8] {
        Relief.mask(width: Int(size.width * scale), height: Int(size.height * scale)) { pixels in
            let text = { (size: Double) in NSAttributedString(string: number, attributes: [.font: fixed(size), .foregroundColor: UIColor.white]) }
            let probe = CTLineGetBoundsWithOptions(CTLineCreateWithAttributedString(text(100)), .useGlyphPathBounds)
            guard probe.width > 0, probe.height > 0 else { return }
            let point = 100 * min(pixels.width / probe.width, pixels.height / probe.height)
            let line = CTLineCreateWithAttributedString(text(point)), box = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
            guard let context = UIGraphicsGetCurrentContext() else { return }
            // CoreText draws upwards from the baseline. The number hangs from the left and stands on the bottom edge.
            context.translateBy(x: -box.minX, y: pixels.height + box.minY)
            context.scaleBy(x: 1, y: -1)
            context.textPosition = .zero
            CTLineDraw(line, context)
        }
    }
}
