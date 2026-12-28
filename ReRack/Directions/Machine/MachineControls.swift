import SwiftUI

/// The hand on the disc. Turning it is the weight, or the clock while resting.
struct DiscControl: View {
    let scene: MachineScene
    @Binding var workout: Workout
    var dial: Dial

    /// Where the thumb is and how far the disc has turned under it, without the soft end.
    private struct Grip { var last: Double; var angle: Double; var tick: Int }
    @State private var grip: Grip?
    @GestureState private var isHeld = false

    private var time: Double { CACurrentMediaTime() }
    private var isResting: Bool { workout.rest != nil }

    var body: some View {
        Circle()
            .fill(.white.opacity(0.001))
            .frame(width: MachineScene.disc.radius * 2, height: MachineScene.disc.radius * 2)
            // Touch down stops the disc, before the thumb has moved at all.
            .gesture(DragGesture(minimumDistance: 0)
                .updating($isHeld) { _, state, _ in state = true }
                .onChanged(turn)
                .onEnded(letGo))
            .onChange(of: isHeld) { _, isOn in if !isOn, grip != nil { drop(velocity: 0) } }
            .accessibilityElement()
            .accessibilityLabel("disc, weight")
            .accessibilityIdentifier("disc")
            .accessibilityValue("\(Say.kg(workout.kg)) kg")
            .accessibilityAdjustableAction(adjust)
            .position(MachineScene.disc.center)
    }

    private func bearing(_ point: CGPoint) -> Double {
        atan2(point.y - MachineScene.disc.radius, point.x - MachineScene.disc.radius)
    }

    private func turn(_ drag: DragGesture.Value) {
        let bearing = bearing(drag.location)
        guard var held = grip else {
            let angle = scene.grab(at: time)
            grip = Grip(last: bearing, angle: angle, tick: Int((angle / Dial.detent).rounded()))
            return
        }
        // The short way round, so crossing nine o'clock is not a full turn back.
        held.angle += remainder(bearing - held.last, 2 * .pi)
        held.last = bearing
        if let rest = workout.rest {
            held.angle = min(max(held.angle, 0), 2 * .pi)
            guard scene.hold(held.angle, at: time) else { return }
            workout.setRest(elapsed: held.angle / (2 * .pi) * rest.seconds, at: DirectionScreen.now)
            let tick = Int((held.angle / Dial.detent).rounded())
            if tick != held.tick { Feel.shared.play(.detent, strength: 0.7) }
            held.tick = tick
        } else {
            scene.hold(dial.resisted(held.angle), at: time)
        }
        grip = held
    }

    private func letGo(_ drag: DragGesture.Value) {
        let x = drag.location.x - MachineScene.disc.radius, y = drag.location.y - MachineScene.disc.radius
        let reach = max(x * x + y * y, 1600)
        drop(velocity: (x * drag.velocity.height - y * drag.velocity.width) / reach)
    }

    /// Hands the speed of the thumb to the disc, which glides to the nearest detent.
    private func drop(velocity: Double) {
        guard let held = grip else { return }
        grip = nil
        if isResting { return scene.returnToClock(at: time) }
        let angle = dial.resisted(held.angle), speed = min(max(velocity, -26), 26)
        scene.letGo(to: dial.rest(from: angle, velocity: speed), velocity: speed, at: time)
    }

    private func adjust(_ direction: AccessibilityAdjustmentDirection) {
        Feel.shared.play(.detent)
        workout.dial(kg: workout.kg + (direction == .increment ? dial.step : -dial.step))
    }
}

/// The hand on the bar. Rolling it up is one more rep.
struct BarControl: View {
    let scene: MachineScene
    var reps: Int
    var change: (Int) -> Void

    private let travel = 18.0
    @State private var start: (reps: Int, roll: Double)?
    @GestureState private var isHeld = false

    var body: some View {
        Rectangle()
            .fill(.white.opacity(0.001))
            .frame(width: 402, height: MachineScene.bar.height)
            .gesture(DragGesture(minimumDistance: 2)
                .updating($isHeld) { _, state, _ in state = true }
                .onChanged { drag in
                    let from = start ?? (reps, scene.rolled(at: CACurrentMediaTime()))
                    start = from
                    scene.rollBar(to: from.roll + drag.translation.height, settles: false, at: CACurrentMediaTime())
                    change(from.reps + Int((-drag.translation.height / travel).rounded()))
                })
            .onChange(of: isHeld) { _, isOn in
                guard !isOn else { return }
                start = nil
                let roll = scene.rolled(at: CACurrentMediaTime())
                scene.rollBar(to: (roll / travel).rounded() * travel, settles: true, at: CACurrentMediaTime())
            }
            .accessibilityElement()
            .accessibilityLabel("bar, reps")
            .accessibilityIdentifier("bar")
            .accessibilityValue("\(reps)")
            .accessibilityAdjustableAction { change(reps + ($0 == .increment ? 1 : -1)) }
            .offset(y: MachineScene.bar.top)
    }
}
