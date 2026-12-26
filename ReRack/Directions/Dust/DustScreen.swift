import SessionCore
import SwiftUI

/// Direction B. One number, one iron, and every kilo lifted today lying at the bottom as a grain.
struct DustScreen: View {
    @State private var workout = DirectionScreen.workout()
    @State private var scene = DustScene()
    @State private var rerouteCount = 0
    /// While a lift is dust, the grains are its row.
    @State private var streaming: UUID?
    @State private var pressed: UUID?
    @State private var marked: Set<UUID> = []
    @State private var typing: Typing?
    /// Counts the changes of the weight. The number stays in front until a moment after the last one.
    @State private var dialled = 0
    @State private var isDialling = false

    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var isCalm
    @Environment(\.dynamicTypeSize) private var typeSize

    /// The lift whose station is taken in the sample, and the one that goes first instead.
    private static let taken = "seated-dumbbell-press", stepsUp = "dumbbell-lateral-raise"
    static let listTop = 62.0, margin = 20.0, width = 362.0
    private var time: Double { CACurrentMediaTime() }
    private var tone: DustTone { DustTone(isDark: scheme == .dark) }
    /// A typed line only just fits the page at the usual size. Any larger and it becomes a list that scrolls.
    private var isLarge: Bool { typeSize > .large }

    var body: some View {
        Page(paper: tone.paper) {
            ZStack(alignment: .topLeading) {
                if workout.isFinished {
                    Receipt(workout: workout, tone: tone, isCalm: isCalm, undo: workout.canUndo ? { undo() } : nil)
                } else {
                    TimelineView(.periodic(from: .now, by: 1)) { _ in page(DirectionScreen.now) }
                }
                Stage(painter: scene, state: look) { scene.show($0, at: time) }
                    .allowsHitTesting(false)
            }
            .foregroundStyle(tone.ink)
        }
        .onAppear {
            scene.show(look, at: time)
            scene.begin(workout, at: time)
        }
        .task { await begin() }
        .task(id: workout.rest) { await finishRest() }
        .task(id: dialled) {
            guard dialled > 0 else { return }
            do { try await Task.sleep(for: .seconds(0.9)) } catch { return }
            isDialling = false
        }
    }

    private var look: DustScene.Look {
        DustScene.Look(isDark: scheme == .dark, number: number, rest: workout.rest, irons: irons, isCalm: isCalm,
                       isFinished: workout.isFinished, isWarmup: workout.kind == .warmup,
                       isDialling: isDialling || typing?.field == .kg, isStreaming: streaming != nil)
    }

    private var number: String {
        if let typed = typing?.shown(.kg) { return typed.isEmpty ? "_" : typed }
        return DustType.number(workout.kg)
    }

    /// Plates for one side of a bar, or the head of one dumbbell.
    private var irons: [DustScene.IronKind] {
        guard let load = workout.current?.exercise.load else { return [] }
        guard load.usesPlates else { return [.init(kg: workout.kg, isPlate: false, isFront: true)] }
        let plates = Sample.platesPerSide(kg: workout.kg, bar: load.barKg)
        // An empty bar still needs something to press.
        guard !plates.isEmpty else { return [.init(kg: load.barKg, isPlate: false, isFront: true)] }
        return plates.enumerated().map { .init(kg: $1, isPlate: true, isFront: $0 == 0) }
    }

    private var stepKg: Double { workout.current?.exercise.load.stepKg ?? 2.5 }

    // MARK: the page

    private func page(_ now: Date) -> some View {
        ZStack(alignment: .topLeading) {
            ears
            list(now)
            NumberKey(name: "weight", value: "\(Say.kg(workout.kg)) kg", step: stepKg, change: { change(kg: workout.kg + $0) },
                      type: { typing = Typing(field: .kg, text: "") }) { Color.clear }
                .frame(width: DustScene.numberFrame.width, height: DustScene.numberFrame.height)
                .offset(x: DustScene.numberFrame.minX, y: DustScene.numberFrame.minY)
            nextSet(now)
            words
            Button { log() } label: { Color.clear.contentShape(Rectangle()) }
                .buttonStyle(PressReporter { isDown in
                    if isDown { Feel.shared.play(.press) }
                    scene.press(isDown, at: time)
                })
                .frame(width: 244, height: 256)
                .offset(x: 402 - 244, y: 618)
                .accessibilityIdentifier("log")
                .accessibilityLabel("log \(Say.kg(workout.kg)) kg by \(workout.reps)")
                .accessibilityValue(irons.contains(where: \.isPlate) ? "each side " + irons.map { "\(Say.kg($0.kg)) kg" }.joined(separator: " and ") : "")
            if typing != nil { TypingField(typing: $typing, done: typed) }
        }
    }

    private var ears: some View {
        HStack {
            // The heap is only a picture. This says how much it is.
            Text(workout.session.name)
                .accessibilityValue("\(workout.session.kilosMoved) kg lifted")
                .onTapGesture(count: 2) { reroute() }
                .accessibilityAction(named: "try a reroute") { reroute() }
            Spacer()
            Text("ends \(Say.clock(workout.finishAt))")
                .accessibilityLabel("ends at \(Say.clock(workout.finishAt))")
        }
        .font(DustType.typed(18))
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .typed()
        .padding(.leading, 34)
        .padding(.trailing, 22)
        .frame(width: 402, height: 36)
        .offset(y: 14)
    }

    // MARK: the list

    @ViewBuilder private func list(_ now: Date) -> some View {
        if isLarge {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) { ForEach(workout.liftsFromNow) { row($0, now) } }
                    .id(order).transition(.opacity)
            }
            .scrollIndicators(.hidden)
            .frame(width: Self.width, height: 238)
            .offset(x: Self.margin, y: Self.listTop)
        } else {
            let lifts = workout.lifts, tops = Self.tops(lifts)
            ZStack(alignment: .topLeading) {
                ForEach(lifts) { lift in
                    row(lift, now)
                        .frame(width: Self.width, height: DustRow.height(lift), alignment: .topLeading)
                        // On the way it is a strip of paper that passes over the others.
                        .background { if streaming != nil, lift.block.exercise.id == Self.stepsUp { tone.paper } }
                        .contentTransition(.identity)
                        .geometryGroup()
                        .opacity(streaming == lift.id ? 0 : streaming == nil && pressed == lift.id ? 0.6 : 1)
                        .offset(y: tops[lift.id] ?? 0)
                        .zIndex(lift.block.exercise.id == Self.stepsUp ? 1 : 0)
                        .allowsHitTesting(false)
                }
                // The words move, the places to touch do not. A button that slides away under a finger loses the tap.
                ForEach(Array(lifts.enumerated()), id: \.offset) { _, lift in
                    if !lift.isCurrent, !lift.block.isDone {
                        Button { reroute() } label: { Color.clear.contentShape(Rectangle()) }
                            .buttonStyle(PressReporter { pressed = $0 ? lift.id : nil })
                            .frame(width: Self.width, height: DustRow.height(lift))
                            .offset(y: tops[lift.id] ?? 0)
                            .accessibilityHidden(true)
                    }
                }
                .zIndex(2)
            }
            .id(order).transition(.opacity)
            .offset(x: Self.margin, y: Self.listTop)
        }
    }

    /// With Reduce Motion the new order is a new list, which fades in over the old one. Nothing slides.
    private var order: Bool { isCalm && workout.isRerouted }

    private func row(_ lift: Lift, _ now: Date) -> some View {
        let isComing = !lift.isCurrent && !lift.block.isDone
        let line = DustRow(lift: lift, now: now, nextKind: workout.kind, isMarked: marked.contains(lift.id), tone: tone)
        return Group {
            if isComing {
                Button { reroute() } label: { line }
                    .buttonStyle(.plain)
                    .accessibilityHint("plays the sample reroute")
                    .accessibilityIdentifier(lift.block.exercise.id)
            } else {
                line
            }
        }
    }

    static func tops(_ lifts: [Lift]) -> [UUID: Double] {
        var y = 0.0
        return lifts.reduce(into: [:]) { tops, lift in
            tops[lift.id] = y
            y += DustRow.height(lift)
        }
    }

    // MARK: under the number

    private func nextSet(_ now: Date) -> some View {
        let left = workout.rest?.left(at: now) ?? 0
        return ZStack(alignment: .topLeading) {
            HStack(spacing: 0) {
                // While the last set is still falling, the big number is not the next one. So this says it.
                Group {
                    if left > 0 && !isCalm {
                        Button { typing = Typing(field: .kg, text: "") } label: {
                            Text("\(Text(number).underline()) kg").frame(minHeight: 52).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    } else {
                        Text("kg")
                    }
                }
                .padding(.trailing, 20)
                .accessibilityHidden(true)
                NumberKey(name: "reps", value: "\(workout.reps)", step: 1, change: { change(reps: workout.reps + Int($0)) },
                          type: { typing = Typing(field: .reps, text: "") }) {
                    // A line under a word means it can be touched.
                    Text("\u{00D7} \(Text(typing?.shown(.reps) ?? "\(workout.reps)").underline())")
                        .frame(minWidth: 84, minHeight: 52, alignment: .leading)
                }
                Spacer(minLength: 0)
                if left > 0 {
                    NumberKey(name: "rest left", value: Say.countdown(left), step: 15, change: { add(rest: $0) }, type: { add(rest: 15) },
                              hint: "double tap for 15 more seconds") {
                        Text(Say.countdown(left)).frame(minWidth: 84, minHeight: 52, alignment: .trailing)
                    }
                    .accessibilityAction(named: "end rest") { workout.endRest() }
                }
            }
            .font(DustType.typed(34, .title))
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            HStack {
                if let last = workout.lastTime { Text("last \(DustType.number(last.kg)) \u{00D7} \(last.reps)") }
                Spacer(minLength: 14)
                if irons.contains(where: \.isPlate) {
                    Text(irons.map { DustType.number($0.kg) }.joined(separator: "+") + " each side")
                } else if workout.current?.exercise.hands == 2 {
                    Text("one in each hand")
                }
            }
            .font(DustType.typed(18))
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .offset(y: 48)
        }
        .typed()
        .frame(width: Self.width, alignment: .leading)
        .offset(x: Self.margin, y: 520)
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: 0) {
            word(kindWord) { workout.nextKind() }
                .accessibilityIdentifier("kind")
                .accessibilityLabel("kind of set")
                .accessibilityValue(kindWord)
                .accessibilityInputLabels([kindWord, "kind of set"])
            if workout.canUndo { word("undo") { undo() }.accessibilityIdentifier("undo").accessibilityLabel("undo the last set") }
        }
        .offset(x: Self.margin, y: 604)
    }

    private var kindWord: String {
        switch workout.kind {
        case .warmup: "warm-up set"
        case .drop: "drop set"
        default: "work set"
        }
    }

    private func word(_ text: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(text)
                .underline()
                .font(DustType.typed(18))
                .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                .typed()
                .frame(minWidth: 52, minHeight: 52, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: what happens

    private func begin() async {
        Feel.shared.prepare()
        guard DirectionScreen.moment == .demo else { return }
        do { try await Task.sleep(for: .seconds(1.2)) } catch { return }
        reroute()
    }

    private func log() {
        guard !workout.isFinished else { return }
        Feel.shared.play(.land)
        // The number that was dialled is the one that falls now.
        isDialling = false
        let number = DustType.number(workout.kg)
        let kilos = workout.log(at: DirectionScreen.now)
        scene.log(number: number, kilos: kilos, rest: workout.rest, at: time)
        AccessibilityNotification.Announcement("logged").post()
    }

    private func undo() {
        workout.undo(at: DirectionScreen.now)
        scene.show(look, at: time)
        scene.rewind(to: workout, at: time)
    }

    private func change(kg: Double) {
        let before = workout.kg
        workout.dial(kg: kg)
        // At once, so the first changed frame already shows the new number in front.
        isDialling = true
        dialled += 1
        if workout.kg != before { Feel.shared.play(workout.current?.exercise.load.usesPlates == true ? .slab : .type) }
    }

    private func change(reps: Int) {
        let before = workout.reps
        workout.dial(reps: reps)
        if workout.reps != before { Feel.shared.play(.type) }
    }

    private func add(rest seconds: Double) {
        workout.addRest(seconds, at: DirectionScreen.now)
        Feel.shared.play(.type)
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

    /// The taken lift turns to dust, streams to its new place and is typed again. The others move over.
    private func reroute() {
        let before = workout.lifts
        guard workout.canReroute, let moving = before.first(where: { $0.block.exercise.id == Self.taken }) else { return }
        rerouteCount += 1
        let turn = rerouteCount
        defer { AccessibilityNotification.Announcement(workout.isRerouted ? "dumbbell lateral raise goes first" : "back to the plan").post() }
        if isCalm || isLarge {
            withAnimation(.easeOut(duration: 0.2)) { workout.reroute(at: DirectionScreen.now) }
            marked = Set(before.filter { [Self.taken, Self.stepsUp].contains($0.block.exercise.id) }.map(\.id))
            Feel.shared.play(.dock)
            after(1) { if turn == rerouteCount { marked = [] } }
            return
        }
        Feel.shared.play(.sand)
        // A second tap on the way finds the grains in the air, and turns them round where they are.
        if streaming == nil {
            var other = workout
            other.reroute(at: DirectionScreen.now)
            let (plan, rerouted) = workout.isRerouted ? (other, workout) : (workout, other)
            if let from = picture(of: moving.id, in: plan.lifts), let to = picture(of: moving.id, in: rerouted.lifts) {
                scene.setWord(from: from, to: to, grains: 1100)
            }
            scene.setReroute(workout.isRerouted, animated: false, at: time)
            streaming = moving.id
        }
        scene.setReroute(!workout.isRerouted, animated: true, at: time)
        withAnimation(.spring(duration: DustScene.rerouteSeconds, bounce: 0)) { workout.reroute(at: DirectionScreen.now) }
        after(DustScene.rerouteSeconds) {
            guard turn == rerouteCount else { return }
            streaming = nil
            Feel.shared.play(.dock)
        }
    }

    /// The row as ink, exactly as it stands on the page.
    private func picture(of id: UUID, in lifts: [Lift]) -> DustScene.Picture? {
        guard let lift = lifts.first(where: { $0.id == id }), let top = Self.tops(lifts)[id] else { return nil }
        let size = CGSize(width: Self.width, height: DustRow.height(lift))
        let row = DustRow(lift: lift, now: DirectionScreen.now, nextKind: .normal, isMarked: false, tone: DustTone(ink: .white, paper: .black))
            .frame(width: size.width, height: size.height, alignment: .topLeading)
            .environment(\.dynamicTypeSize, typeSize)
        let renderer = ImageRenderer(content: row)
        renderer.scale = 3
        guard let image = renderer.cgImage else { return nil }
        let mask = Relief.mask(width: image.width, height: image.height) { UIImage(cgImage: image).draw(in: CGRect(origin: .zero, size: $0)) }
        return .init(mask: mask, width: image.width, height: image.height,
                     frame: CGRect(origin: CGPoint(x: Self.margin, y: Self.listTop + top), size: size))
    }
}

struct DustTone: Equatable {
    var ink: Color
    var paper: Color
}

extension DustTone {
    init(isDark: Bool) {
        self.init(ink: Color(white: isDark ? 0.945 : 0.04), paper: Color(white: isDark ? 0 : 0.91))
    }
}

/// One lift, typed on one line, with its station under it while it is still to come.
struct DustRow: View {
    var lift: Lift
    var now: Date
    var nextKind: SetKind
    var isMarked: Bool
    var tone: DustTone

    static func height(_ lift: Lift) -> Double { lift.block.isDone ? 22 : lift.isCurrent ? 28 : 46 }
    private var isComing: Bool { !lift.isCurrent && !lift.block.isDone }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            Text(lift.isCurrent ? "now" : Say.clock(lift.startsAt))
                .padding(.trailing, 8)
                .frame(minWidth: 51, alignment: .leading)
                .fixedSize()
            VStack(alignment: .leading, spacing: 1) {
                HStack(alignment: .firstTextBaseline, spacing: 0) {
                    Text(lift.name)
                        .underline(isMarked)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 6)
                    sets
                }
                if isComing { station.font(DustType.typed(14, .subheadline)) }
            }
        }
        .font(lift.block.isDone ? DustType.typed(14, .subheadline) : DustType.typed(17))
        .foregroundStyle(lift.block.isDone ? tone.ink.mix(with: tone.paper, by: 0.36) : tone.ink)
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .typed(Double(lift.name.utf8.reduce(0) { $0 + Int($1) }))
        .frame(maxHeight: .infinity, alignment: .topLeading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
    }

    @ViewBuilder private var sets: some View {
        if isComing {
            Text("\(lift.block.sets.count) \u{00D7} \(lift.block.sets.first?.targetReps ?? 0)")
        } else {
            HStack(alignment: .firstTextBaseline, spacing: 9) {
                ForEach(Array(lift.block.sets.enumerated()), id: \.offset) { index, set in
                    HStack(alignment: .firstTextBaseline, spacing: 1) {
                        Text(written(set, isNext: index == lift.block.sets.firstIndex { $0.logged == nil }))
                        if lift.isRecord(index) { Text("pr").font(DustType.typed(11, .caption2)).baselineOffset(6) }
                    }
                }
            }
        }
    }

    /// A warm-up is typed in brackets, and a drop set hangs on to the one before it.
    private func written(_ set: SessionSet, isNext: Bool) -> String {
        let reps = set.logged.map { "\($0.reps)" } ?? "_"
        return switch isNext ? nextKind : set.kind {
        case .warmup: "(\(reps))"
        case .drop: "+\(reps)"
        default: reps
        }
    }

    @ViewBuilder private var station: some View {
        switch lift.station {
        case .free:
            Text("\(lift.stationName) free")
        case .busy:
            Text("\(lift.stationName) \(lift.stationWord(at: now))")
                .foregroundStyle(tone.paper)
                .padding(.horizontal, 4)
                .background(tone.ink)
                .padding(.leading, -4)
        case .gone:
            Text("\(Text(lift.stationName).strikethrough()) broken")
        }
    }

    private var spoken: String {
        if lift.block.isDone { return "\(lift.name), done. \(lift.spokenSets)" }
        if lift.isCurrent {
            return "\(lift.name), now, \(lift.block.sets.count { $0.logged != nil }) of \(lift.block.sets.count) sets done. \(lift.spokenSets)"
        }
        return "\(lift.name) at \(Say.clock(lift.startsAt)), \(lift.block.sets.count) sets, \(lift.stationName) \(lift.stationWord(at: now))"
    }
}

/// The finish, a line at a time.
struct Receipt: View {
    var workout: Workout
    var tone: DustTone
    var isCalm: Bool
    var undo: (() -> Void)?

    @State private var printed = 0

    private enum Line { case text(String, String), rule, total(String, String) }

    private var lines: [Line] {
        let session = workout.session
        var lines: [Line] = [.total(session.name, Say.clock(workout.finishAt)), .rule]
        for lift in workout.lifts {
            lines.append(.text(lift.name, ""))
            for (index, set) in lift.block.sets.enumerated() {
                guard let logged = set.logged else { continue }
                let hands = lift.block.exercise.hands == 2 ? "2 \u{00D7} " : ""
                lines.append(.text("  \(hands)\(DustType.number(logged.kg ?? 0)) \u{00D7} \(logged.reps)" + (lift.isRecord(index) ? "  pr" : ""),
                                   lift.block.exercise.kilos(kg: logged.kg ?? 0, reps: logged.reps).formatted()))
            }
        }
        lines += [.rule, .total("lifted", "\(session.kilosMoved.formatted()) kg"), .text("time", "\(workout.minutes) min")]
        return lines
    }

    var body: some View {
        let lines = lines
        ScrollView {
            VStack(spacing: 0) {
                ForEach(0..<min(printed, lines.count), id: \.self) { index in
                    switch lines[index] {
                    case .text(let left, let right): entry(left, right).font(DustType.typed(15, .subheadline))
                    case .total(let left, let right): entry(left, right).font(DustType.typed(24, .title2)).padding(.vertical, 2)
                    case .rule: Text(String(repeating: "-", count: 60)).font(DustType.typed(15, .subheadline)).fixedSize()
                        .frame(width: DustScreen.width, alignment: .leading).clipped().accessibilityHidden(true)
                    }
                }
                if let undo, printed >= lines.count {
                    Button(action: undo) {
                        Text("undo").font(DustType.typed(18)).underline().frame(minWidth: 88, minHeight: 52).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("undo")
                    .accessibilityLabel("undo the last set")
                }
            }
            .typed()
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
        .frame(width: DustScreen.width, height: 656, alignment: .top)
        .offset(x: DustScreen.margin, y: DustScreen.listTop)
        .task {
            if isCalm { printed = lines.count }
            // A till prints about sixteen lines a second.
            while printed < lines.count {
                do { try await Task.sleep(for: .milliseconds(60)) } catch { return }
                printed += 1
                Feel.shared.play(.type, strength: 0.4)
            }
        }
    }

    private func entry(_ left: String, _ right: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(left)
            Spacer(minLength: 8)
            Text(right)
        }
        .accessibilityElement(children: .combine)
    }
}

extension View {
    /// Ink from a ribbon: worn in places, and in different places for every `strike`.
    func typed(_ strike: Double = 0) -> some View { colorEffect(ShaderLibrary.ribbon(.float(strike))) }
}
