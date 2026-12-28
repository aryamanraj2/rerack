import SessionCore
import SwiftUI

/// Direction A. A loaded bar seen from the front: the plate is the weight and the rest, the bar is the reps.
struct MachineScreen: View {
    @State private var workout = DirectionScreen.workout()
    @State private var scene = MachineScene()
    @State private var rerouteProgress = DirectionScreen.moment == .rerouted ? 1.0 : 0
    @State private var rerouteCount = 0
    @State private var marked: Set<UUID> = []
    @State private var typing: Typing?

    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var isCalm
    @Environment(\.dynamicTypeSize) private var typeSize

    @Environment(\.scenePhase) private var phase

    /// Above this the words no longer fit beside the cells, and the staircase becomes a list that scrolls.
    private var isLarge: Bool { typeSize > .xLarge }
    private var time: Double { CACurrentMediaTime() }

    var body: some View {
        Page(paper: .black) {
            ZStack(alignment: .topLeading) {
                Stage(painter: scene, state: look) { scene.show($0, at: time) }
                glass
                controls
            }
        }
        .task { await begin() }
        .task(id: workout.rest) { await finishRest() }
        .onChange(of: phase) { followTilt() }
        .onDisappear { Tilt.shared.stop() }
    }

    private var look: MachineScene.Look { .init(workout, isDark: scheme == .dark, isCalm: isCalm) }
    private var dial: Dial { Dial(workout) }

    // MARK: the display

    private var glass: some View {
        TimelineView(.periodic(from: .now, by: 1)) { _ in
            let now = DirectionScreen.now
            ZStack(alignment: .topLeading) {
                ears
                if isLarge {
                    PlainList(lifts: workout.liftsFromNow, now: now, marked: marked) { _ in reroute() }
                        .id(workout.isRerouted).transition(.opacity)
                        .frame(width: 370, height: 160)
                        .offset(x: 16, y: 116)
                } else {
                    staircase(now)
                        // With Reduce Motion the new order fades in over the old one. Nothing slides.
                        .id(isCalm && workout.isRerouted).transition(.opacity)
                        .offset(y: 64)
                }
                if let rest = workout.rest, rest.left(at: now) > 0 { restTime(rest, at: now) }
                if workout.isFinished { total } else { numbers(now) }
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
    }

    /// Left and right of the island: what this is, and when it ends.
    private var ears: some View {
        HStack {
            Text(workout.session.name)
                .onTapGesture(count: 2) { reroute() }
                .accessibilityAction(named: "try a reroute") { reroute() }
            Spacer()
            Text("ends \(Say.clock(workout.finishAt))")
                .monospacedDigit()
                .accessibilityLabel("ends at \(Say.clock(workout.finishAt))")
        }
        .font(MachineType.label(17))
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .foregroundStyle(.white)
        .padding(.leading, 34)
        .padding(.trailing, 22)
        .frame(width: 402, height: 36)
        .offset(y: 14)
    }

    private func staircase(_ now: Date) -> some View {
        var other = workout
        other.reroute(at: now)
        return Staircase(lifts: workout.lifts, others: other.lifts, progress: rerouteProgress, isRerouted: workout.isRerouted,
                         start: workout.session.startedAt, finish: workout.finishAt, now: now, nextKind: workout.kind,
                         marked: marked, isResting: (workout.rest?.left(at: now) ?? 0) > 0, open: { _ in reroute() })
    }

    private func restTime(_ rest: Workout.Rest, at now: Date) -> some View {
        let parts = Say.countdown(rest.left(at: now)).split(separator: ":")
        let size = CGSize(width: 25, height: 46)
        return HStack(spacing: 6) {
            Segments(text: String(parts.first ?? ""), slots: 1, digit: size, weight: 9)
            VStack(spacing: 10) { ForEach(0..<2, id: \.self) { _ in Rectangle().fill(.white).frame(width: 6, height: 6) } }
            Segments(text: String(parts.last ?? ""), slots: 2, digit: size, weight: 9)
        }
        .frame(width: 370, height: size.height, alignment: .trailing)
        .offset(x: 16, y: 66)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("rest left")
        .accessibilityIdentifier("rest left")
        .accessibilityValue(Say.countdown(rest.left(at: now)))
        .accessibilityAdjustableAction { direction in
            workout.setRest(elapsed: rest.elapsed(at: DirectionScreen.now) + (direction == .increment ? -15 : 15), at: DirectionScreen.now)
        }
        .accessibilityAction(named: "end rest") { workout.endRest() }
    }

    private func numbers(_ now: Date) -> some View {
        let last = workout.lastTime
        let slots = max(workout.kg, last?.kg ?? 0) >= 100 ? 3 : 2
        // Three digits stand closer, so the reps never move.
        let digit = CGSize(width: slots == 3 ? 47 : Segments.digit.width, height: Segments.digit.height)
        return ZStack(alignment: .topLeading) {
            if let lift = workout.lifts.first(where: \.isCurrent) {
                HStack(alignment: .firstTextBaseline) {
                    // In large type the list above already says which lift it is.
                    if !isLarge {
                        Text(lift.name)
                        if lift.hasRecord { Text("pr").font(MachineType.label(13)).foregroundStyle(Color(white: 0.72)) }
                    }
                    Spacer(minLength: 8)
                    if let last { Text("last \(Say.kg(last.kg)) \u{00D7} \(last.reps)").monospacedDigit() }
                }
                .font(MachineType.label(17))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(width: 370, height: isLarge ? 44 : 20)
                .offset(x: 16, y: isLarge ? 280 : 288)
                if !isLarge { station(lift, now) }
            }
            NumberKey(name: "weight", value: "\(Say.kg(workout.kg)) kg", step: dial.step, change: { change(kg: workout.kg + $0) },
                      type: { typing = Typing(field: .kg, text: "") }) {
                Segments(text: typing?.shown(.kg) ?? Say.kg(workout.kg), ghost: last.map { Say.kg($0.kg) } ?? "", slots: slots, fractionSlot: true, digit: digit)
                    .overlay(alignment: .topLeading) {
                        Text(workout.current?.exercise.hands == 2 ? "kg each" : "kg")
                            .font(MachineType.label(20)).dynamicTypeSize(.large).foregroundStyle(.white).fixedSize()
                            .offset(x: Segments.width(slots: slots, fraction: false, digit: digit) + 10, y: -4)
                    }
            }
            .offset(x: 16, y: 330)
            Multiply().stroke(.white, lineWidth: 4).frame(width: 18, height: 18)
                .offset(x: slots == 3 ? 236 : 220, y: slots == 3 ? 336 : 373)
                .accessibilityHidden(true)
            NumberKey(name: "reps", value: "\(workout.reps)", step: 1, change: { change(reps: workout.reps + Int($0)) },
                      type: { typing = Typing(field: .reps, text: "") }) {
                Segments(text: typing?.shown(.reps) ?? "\(workout.reps)", ghost: last.map { "\($0.reps)" } ?? "")
            }
            .offset(x: 386 - Segments.width(slots: 2, fraction: false, digit: Segments.digit), y: 330)
            if typing != nil { TypingField(typing: $typing, done: typed) }
        }
    }

    /// The end of the day: everything lifted, in the same digits.
    private var total: some View {
        let kilos = "\(workout.session.kilosMoved)", sets = workout.session.blocks.flatMap(\.sets).count { $0.logged != nil }
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("lifted")
                Spacer()
                Text("\(sets) sets in \(workout.minutes) min").monospacedDigit()
            }
            .font(MachineType.label(17))
            .frame(width: 370)
            HStack(alignment: .top, spacing: 10) {
                Segments(text: kilos, slots: kilos.count, isSet: true)
                Text("kg").font(MachineType.label(20)).dynamicTypeSize(.large)
            }
        }
        .foregroundStyle(.white)
        .offset(x: 16, y: 296)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("lifted \(kilos) kg, \(sets) sets in \(workout.minutes) minutes")
    }

    private func station(_ lift: Lift, _ now: Date) -> some View {
        HStack(spacing: 7) {
            Lamp(station: lift.station, size: 9)
            Text("\(lift.stationName) \(lift.stationWord(at: now))")
            if workout.kind != .normal { Text(workout.kind == .warmup ? "warm-up set" : "drop set").foregroundStyle(.white) }
        }
        .font(MachineType.label(13, .footnote))
        .foregroundStyle(Color(white: 0.72))
        .lineLimit(1)
        .frame(height: 16)
        .offset(x: 16, y: 309)
        .accessibilityElement(children: .combine)
    }

    // MARK: what the hand touches

    private var controls: some View {
        ZStack(alignment: .topLeading) {
            DiscControl(scene: scene, workout: $workout, dial: dial)
                // While resting, "rest left" on the display says and does the same, and keeps time.
                .accessibilityHidden(workout.rest != nil || workout.isFinished)
            BarControl(scene: scene, reps: workout.reps) { change(reps: $0) }
                .accessibilityHidden(workout.isFinished)
            if let plates = look.platesPerSide { castNumbers(plates) }
            Button { log() } label: { Circle().fill(.white.opacity(0.001)) }
                .buttonStyle(PressReporter { isDown in
                    if isDown { Feel.shared.play(.press) }
                    scene.press(.cap, isDown, at: time)
                })
                .frame(width: MachineScene.cap * 2, height: MachineScene.cap * 2)
                .position(MachineScene.disc.center)
                .disabled(workout.isFinished)
                .accessibilityIdentifier("log")
                .accessibilityLabel("log \(Say.kg(workout.kg)) kg by \(workout.reps)")
            faceKey("undo", at: MachineScene.undoKey, part: .undo) { undo() }
                .disabled(!workout.canUndo)
                .opacity(workout.canUndo ? 1 : 0.3)
                .accessibilityIdentifier("undo")
                .accessibilityLabel("undo the last set")
            Text("reps")
                .font(MachineType.label(15)).dynamicTypeSize(.large)
                .foregroundStyle(Color(white: 0.92))
                .position(x: MachineScene.ring, y: MachineScene.bar.top + MachineScene.bar.height / 2)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            faceKey(kindWord.replacing(" ", with: "\n"), at: MachineScene.kindKey, part: .kind) { workout.nextKind() }
                // The day is over, so there is no next set for it to change.
                .opacity(workout.isFinished ? 0 : 1)
                .disabled(workout.isFinished)
                .accessibilityHidden(workout.isFinished)
                .accessibilityIdentifier("kind")
                .accessibilityLabel("kind of set")
                .accessibilityValue(kindWord)
                .accessibilityInputLabels([kindWord, "kind of set"])
        }
        .frame(width: 402, height: 874)
    }

    /// The number on each plate, on its edge where you read it in the gym.
    private func castNumbers(_ plates: [Double]) -> some View {
        let places = MachineScene.places(plates)
        return ZStack {
            // A plate is the same one while everything inside it on the bar is the same.
            ForEach(plates.indices, id: \.self) { index in
                let kg = plates[index]
                Text(Say.kg(kg))
                    .font(MachineType.label(min(MachineScene.size(kg).half * 1.2, 16)))
                    .dynamicTypeSize(.large)
                    .foregroundStyle(Color(white: 0.92))
                    .fixedSize()
                    .rotationEffect(.degrees(-90))
                    .position(x: places[index], y: MachineScene.bar.top + MachineScene.bar.height / 2)
                    // The number rides on its plate: the same spring, the same way.
                    .transition(.asymmetric(insertion: .offset(x: 460 - places[index]).animation(.spring(duration: MachineScene.slide(index), bounce: 0)),
                                            removal: .offset(x: 460 - places[index]).animation(.spring(duration: 0.26, bounce: 0))))
                    .id(plates.prefix(index + 1).description)
            }
        }
        .animation(isCalm ? nil : .spring(duration: 0.3, bounce: 0), value: plates)
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(plates.isEmpty ? "empty bar" : "each side " + plates.map { "\(Say.kg($0)) kg" }.joined(separator: " and "))
    }

    private var kindWord: String {
        switch workout.kind {
        case .warmup: "warm-up set"
        case .drop: "drop set"
        default: "work set"
        }
    }

    private func faceKey(_ word: String, at point: CGPoint, part: MachineScene.Part, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(word)
                .font(MachineType.label(word.contains("\n") ? 12 : 14, .footnote))
                .multilineTextAlignment(.center)
                .lineSpacing(-2)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .padding(2)
                .dynamicTypeSize(...DynamicTypeSize.xLarge)
                .foregroundStyle(scheme == .dark ? Color(white: 0.90) : Color(white: 0.06))
                .frame(width: MachineScene.keyRadius * 2, height: MachineScene.keyRadius * 2)
                .contentShape(Circle())
        }
        .buttonStyle(PressReporter { isDown in
            if isDown { Feel.shared.play(.key) }
            scene.press(part, isDown, at: time)
        })
        .position(point)
    }

    // MARK: what happens

    private func begin() async {
        Feel.shared.prepare()
        followTilt()
        scene.onDetent = { detent in
            Feel.shared.play(.detent)
            workout.dial(kg: dial.kg(at: Double(detent) * Dial.detent))
        }
        guard DirectionScreen.moment == .demo else { return }
        do { try await Task.sleep(for: .seconds(1.2)) } catch { return }
        reroute()
    }

    /// The light moves with the phone, but not for someone who asked for less motion, and not in a pocket.
    private func followTilt() {
        if phase == .background || isCalm { Tilt.shared.stop() } else { Tilt.shared.follow { scene.stage?.wake() } }
    }

    private func log() {
        guard !workout.isFinished else { return }
        Feel.shared.play(.land)
        workout.log(at: DirectionScreen.now)
        scene.knock(at: time)
        AccessibilityNotification.Announcement("logged").post()
    }

    private func undo() { workout.undo(at: DirectionScreen.now) }

    private func change(kg: Double) {
        let before = workout.kg
        workout.dial(kg: kg)
        guard workout.kg != before else { return }
        Feel.shared.play(workout.current?.exercise.load.usesPlates == true ? .slab : .detent)
    }

    private func change(reps: Int) {
        let before = workout.reps
        workout.dial(reps: reps)
        if workout.reps != before { Feel.shared.play(.roll) }
    }

    private func typed(_ entry: Typing) {
        typing = nil
        guard let value = entry.number else { return }
        switch entry.field {
        case .kg: change(kg: min(value, 999))
        case .reps: change(reps: Int(min(value, 99)))
        }
    }

    private func finishRest() async {
        guard let rest = workout.rest else { return }
        do { try await Task.sleep(for: .seconds(max(rest.left(at: DirectionScreen.now), 0))) } catch { return }
        guard workout.rest == rest else { return }
        Feel.shared.play(.over)
        AccessibilityNotification.Announcement("rest is over").post()
        workout.endRest()
    }

    /// Taken, and taken back. Both ways are the same path, so either can start while the other is still moving.
    private func reroute() {
        guard workout.canReroute else { return }
        rerouteCount += 1
        let turn = rerouteCount
        defer { AccessibilityNotification.Announcement(workout.isRerouted ? "dumbbell lateral raise goes first" : "back to the plan").post() }
        if isCalm || isLarge {
            withAnimation(.easeOut(duration: 0.2)) {
                workout.reroute(at: DirectionScreen.now)
                rerouteProgress = workout.isRerouted ? 1 : 0
            }
            marked = Set(workout.lifts.filter { ["seated-dumbbell-press", "dumbbell-lateral-raise"].contains($0.block.exercise.id) }.map(\.id))
            Feel.shared.play(.dock)
            after(1) { if turn == rerouteCount { marked = [] } }
            return
        }
        workout.reroute(at: DirectionScreen.now)
        Feel.shared.play(.slide)
        withAnimation(.spring(duration: 0.7, bounce: 0)) { rerouteProgress = workout.isRerouted ? 1 : 0 }
        after(0.7) { if turn == rerouteCount { Feel.shared.play(.dock) } }
    }
}

private nonisolated struct Multiply: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: rect.origin)
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.move(to: CGPoint(x: rect.maxX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        }
    }
}

/// Tells the metal underneath when a finger is on the button, from the first touch.
struct PressReporter: ButtonStyle {
    var changed: (Bool) -> Void

    func makeBody(configuration: Configuration) -> some View {
        configuration.label.onChange(of: configuration.isPressed) { _, isDown in changed(isDown) }
    }
}
