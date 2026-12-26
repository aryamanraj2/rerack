import Metal
import QuartzCore
import SwiftUI

/// Something that draws itself with Metal and knows when it is done moving.
protocol StagePainter: AnyObject {
    /// The view it is drawn in. Wake it when something has changed.
    var stage: StageView? { get set }
    /// False when it is drawn over the page instead of being the page.
    var isOpaque: Bool { get }
    /// Frames a second it needs right now. Nil means it is still, and nothing is drawn.
    func pace(at time: Double) -> Float?
    func paint(_ commands: MTLCommandBuffer, into target: MTLTexture, scale: Double, at time: Double)
}

/// The one GPU connection. Nil only on hardware without Metal, where the screens still work without their picture.
struct GPU {
    let device: MTLDevice
    let queue: MTLCommandQueue
    let library: MTLLibrary

    static let shared = GPU()

    private init?() {
        guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue(),
              let library = device.makeDefaultLibrary() else { return nil }
        (self.device, self.queue, self.library) = (device, queue, library)
    }

    func pipeline(_ vertex: String, _ fragment: String, format: MTLPixelFormat = .bgra8Unorm, blends: Bool = false) -> MTLRenderPipelineState? {
        let descriptor = MTLRenderPipelineDescriptor()
        descriptor.vertexFunction = library.makeFunction(name: vertex)
        descriptor.fragmentFunction = library.makeFunction(name: fragment)
        guard descriptor.vertexFunction != nil, descriptor.fragmentFunction != nil,
              let color = descriptor.colorAttachments[0] else { return nil }
        color.pixelFormat = format
        if blends {
            color.isBlendingEnabled = true
            color.sourceRGBBlendFactor = .sourceAlpha
            color.destinationRGBBlendFactor = .oneMinusSourceAlpha
            color.destinationAlphaBlendFactor = .oneMinusSourceAlpha
        }
        do { return try device.makeRenderPipelineState(descriptor: descriptor) } catch {
            assertionFailure("\(fragment) did not build: \(error)")
            return nil
        }
    }

    func texture(_ format: MTLPixelFormat, width: Int, height: Int, usage: MTLTextureUsage) -> MTLTexture? {
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: format, width: max(width, 1), height: max(height, 1), mipmapped: false)
        descriptor.usage = usage
        return device.makeTexture(descriptor: descriptor)
    }
}

/// A full size Metal layer. Its display link sleeps whenever the painter is still.
final class StageView: UIView {
    override class var layerClass: AnyClass { CAMetalLayer.self }

    private let painter: StagePainter
    private var link: CADisplayLink?

    init(painter: StagePainter) {
        self.painter = painter
        super.init(frame: .zero)
        painter.stage = self
        isUserInteractionEnabled = false
        isAccessibilityElement = false
        guard let metal = layer as? CAMetalLayer else { return }
        isOpaque = painter.isOpaque
        metal.isOpaque = painter.isOpaque
        metal.device = GPU.shared?.device
        metal.pixelFormat = .bgra8Unorm
        metal.colorspace = CGColorSpace(name: CGColorSpace.sRGB)
        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(sleep), name: UIApplication.didEnterBackgroundNotification, object: nil)
        center.addObserver(self, selector: #selector(wake), name: UIApplication.willEnterForegroundNotification, object: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        link?.invalidate()
        link = nil
        guard window != nil else { return }
        let link = CADisplayLink(target: self, selector: #selector(tick))
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard let metal = layer as? CAMetalLayer else { return }
        let scale = window?.screen.scale ?? traitCollection.displayScale
        metal.drawableSize = CGSize(width: bounds.width * scale, height: bounds.height * scale)
        wake()
    }

    /// Draws the next frame, then goes on for as long as the painter asks.
    @objc func wake() { link?.isPaused = false }
    @objc private func sleep() { link?.isPaused = true }

    @objc private func tick(_ link: CADisplayLink) {
        let time = CACurrentMediaTime()
        draw(at: time)
        guard let pace = painter.pace(at: time) else { return sleep() }
        let range = CAFrameRateRange(minimum: min(pace, 30), maximum: pace, preferred: pace)
        if link.preferredFrameRateRange != range { link.preferredFrameRateRange = range }
    }

    /// `withViews` puts the picture on screen in the same frame as what SwiftUI is about to change. It waits for the GPU, so it is not for every frame.
    func draw(at time: Double, withViews: Bool = false) {
        guard bounds.width > 0, let metal = layer as? CAMetalLayer, let drawable = metal.nextDrawable(),
              let commands = GPU.shared?.queue.makeCommandBuffer() else { return }
        painter.paint(commands, into: drawable.texture, scale: metal.drawableSize.width / bounds.width, at: time)
        metal.presentsWithTransaction = withViews
        if withViews {
            commands.commit()
            commands.waitUntilScheduled()
            drawable.present()
        } else {
            commands.present(drawable)
            commands.commit()
        }
        FrameLog.shared?.note(time)
    }
}

/// Puts a painter on screen. Any new `state` wakes it.
struct Stage<State: Equatable>: UIViewRepresentable {
    let painter: StagePainter
    /// What the picture shows. The painter reads it from `apply`, on the frame it changes.
    var state: State
    var apply: (State) -> Void

    func makeUIView(context: Context) -> StageView { StageView(painter: painter) }

    func updateUIView(_ view: StageView, context: Context) {
        apply(state)
        view.wake()
    }
}

/// With `-frames`, writes how long frames took to the console every two seconds.
final class FrameLog {
    static let shared = ProcessInfo.processInfo.arguments.contains("-frames") ? FrameLog() : nil

    private var last = 0.0
    private var gaps: [Double] = []

    func note(_ time: Double) {
        if last > 0, time - last < 0.25 { gaps.append((time - last) * 1000) }
        last = time
        guard gaps.reduce(0, +) > 2000 else { return }
        let sorted = gaps.sorted()
        let line = String(format: "frames %d  median %.1f ms  worst 5%% %.1f ms  longest %.1f ms", sorted.count,
                          sorted[sorted.count / 2], sorted[sorted.count * 95 / 100], sorted.last ?? 0)
        print(line)
        gaps.removeAll()
    }
}
