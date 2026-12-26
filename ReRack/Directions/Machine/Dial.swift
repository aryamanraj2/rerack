import Foundation

/// The disc as numbers. Clockwise is heavier, and the line at the top is what the plan asks for.
struct Dial: Equatable {
    static let detentsPerTurn = 30
    static let detent = 2 * Double.pi / Double(detentsPerTurn)

    var home: Double
    var step: Double
    var lowest: Double

    init(home: Double, step: Double, lowest: Double) { (self.home, self.step, self.lowest) = (home, step, lowest) }

    init(_ workout: Workout) {
        let load = workout.current?.exercise.load ?? .dumbbell
        self.init(home: workout.target?.targetKg ?? 0, step: load.stepKg, lowest: load.barKg)
    }

    func kg(at angle: Double) -> Double {
        max(home + (angle / Self.detent).rounded() * step, lowest)
    }

    func turn(to kg: Double) -> Double {
        (kg - home) / step * Self.detent
    }

    /// Where a flick lands: glide out the speed, then the nearest detent that is a real weight.
    func rest(from angle: Double, velocity: Double) -> Double {
        let glide = 0.32
        let detents = ((angle + velocity * glide) / Self.detent).rounded()
        return max(detents * Self.detent, (turn(to: lowest) / Self.detent).rounded(.up) * Self.detent)
    }

    /// Past the lowest weight the disc still gives, less and less, and never gets there.
    func resisted(_ angle: Double) -> Double {
        let end = turn(to: lowest)
        guard angle < end else { return angle }
        let over = end - angle, room = 1.2
        return end - (over * room * 0.55) / (room + 0.55 * over)
    }

    /// While resting the disc is a clock: once round, and the line is at the top when it is time.
    static func restAngle(elapsed: Double, of seconds: Double) -> Double {
        2 * .pi * min(max(elapsed / seconds, 0), 1)
    }
}
