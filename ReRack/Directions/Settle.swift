import SwiftUI

/// A spring on the display link's clock. It can be sent somewhere new at any moment, and keeps its speed.
struct Settle: Equatable {
    private(set) var to: Double
    private var from: Double
    private var speed = 0.0
    private var start = 0.0
    private var spring = Spring(duration: 0.3, bounce: 0)

    init(_ value: Double) { (from, to) = (value, value) }

    func value(at time: Double) -> Double {
        guard isMoving(at: time) else { return to }
        return from + spring.value(target: to - from, initialVelocity: speed, time: max(time - start, 0))
    }

    func velocity(at time: Double) -> Double {
        guard isMoving(at: time) else { return 0 }
        return spring.velocity(target: to - from, initialVelocity: speed, time: max(time - start, 0))
    }

    func isMoving(at time: Double) -> Bool {
        time - start < spring.settlingDuration(target: to - from, initialVelocity: speed, epsilon: 0.0005) && (from != to || speed != 0)
    }

    mutating func go(to target: Double, in seconds: Double, bounce: Double = 0, at time: Double, velocity: Double? = nil) {
        let now = value(at: time), pace = velocity ?? self.velocity(at: time)
        (from, speed, start, to) = (now, pace, time, target)
        spring = Spring(duration: seconds, bounce: bounce)
    }

    mutating func jump(to value: Double) { self = Settle(value) }
}
