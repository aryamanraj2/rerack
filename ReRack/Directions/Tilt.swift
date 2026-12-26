import CoreMotion
import Foundation
import QuartzCore

/// Where the lamp is, from how the phone is held. One value, so `-tilt 0.4` can hold it and `-tilt swing` can move it.
final class Tilt {
    static let shared = Tilt()

    private let motion = CMMotionManager()
    private let fixed = UserDefaults.standard.string(forKey: "tilt")
    private(set) var value = SIMD2<Float>.zero

    var swings: Bool { fixed == "swing" }

    /// Calls back only when the lamp has moved far enough to see.
    func follow(_ moved: @escaping () -> Void) {
        if let fixed, let amount = Float(fixed) { value = [amount, amount * 0.5] }
        guard fixed == nil, motion.isDeviceMotionAvailable, !motion.isDeviceMotionActive else { return }
        motion.deviceMotionUpdateInterval = 1 / 30
        motion.startDeviceMotionUpdates(to: .main) { [weak self] sample, _ in
            guard let self, let gravity = sample?.gravity else { return }
            // Held at 45 degrees is the resting pose.
            let next = SIMD2(Float(gravity.x), Float(gravity.y) + 0.7) * 0.6
            let step = next - self.value
            guard abs(step.x) + abs(step.y) > 0.012 else { return }
            self.value += step * 0.35
            moved()
        }
    }

    func stop() { motion.stopDeviceMotionUpdates() }

    func swing(at time: Double) {
        if swings { value = [Float(sin(time * 1.1)) * 0.45, Float(cos(time * 0.8)) * 0.18] }
    }
}
