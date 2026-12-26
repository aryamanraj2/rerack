import SessionCore
import SwiftUI

/// The session as a sequence. One track for each lift, one cell for each set, time from left to right.
struct Staircase: View {
    var lifts: [Lift]
    /// The same lifts as they stand after the other tap: rerouted if they are not, and back if they are.
    var others: [Lift]
    /// 0 is the plan, 1 is the reroute. Everything between is one continuous path, so it can turn round anywhere.
    var progress: Double
    var isRerouted: Bool
    var start: Date
    var finish: Date
    var now: Date
    var nextKind: SetKind
    var marked: Set<UUID>
    /// The rest time hangs in the corner, over the first two rows.
    var isResting: Bool
    var open: (Lift) -> Void

    static let left = 16.0, right = 386.0, height = 222.0

    private func x(_ date: Date) -> Double {
        Self.left + (Self.right - Self.left) * date.timeIntervalSince(start) / max(finish.timeIntervalSince(start), 1)
    }

    /// The coming lifts share what the others leave. They start under the rest time, which hangs in the corner.
    private func height(_ lift: Lift) -> Double {
        if lift.block.isDone { return 22 }
        let done = lifts.filter(\.block.isDone).count, current = lifts.contains(where: \.isCurrent) ? max(50 - Double(done) * 22, 32) : 0
        if lift.isCurrent { return current }
        return min((Self.height - Double(done) * 22 - current) / Double(max(lifts.count - done - 1, 1)), 46)
    }

    /// Where each lift stands in one order.
    private func places(_ order: [Lift]) -> [UUID: CGPoint] {
        var y = 0.0
        var result: [UUID: CGPoint] = [:]
        for lift in order {
            result[lift.id] = CGPoint(x: x(lift.startsAt), y: y)
            y += height(lift)
        }
        return result
    }

    var body: some View {
        let plan = places(isRerouted ? others : lifts), reroute = places(isRerouted ? lifts : others)
        let finished = Double(lifts.filter(\.block.isDone).count) * 22
        return ZStack(alignment: .topLeading) {
            NowLine(time: Say.clock(now), height: Self.height - finished)
                .offset(x: x(now), y: finished)
            ForEach(lifts) { lift in
                if let from = plan[lift.id], let to = reroute[lift.id] {
                    Track(lift: lift, height: height(lift), pointsPerSecond: (Self.right - Self.left) / max(finish.timeIntervalSince(start), 1),
                          x: x, now: now, nextKind: nextKind, isMarked: marked.contains(lift.id),
                          edge: isResting && to.y < 44 ? 268 : 394, open: { open(lift) })
                        .modifier(Carriage(progress: progress, from: from, to: to))
                        // Whatever moves forward in time passes in front.
                        .zIndex(to.y < from.y ? 1 : 0)
                }
            }
        }
        .frame(width: 402, height: Self.height, alignment: .topLeading)
    }
}

/// The same session for very large type: no room for a picture, so one lift under the other, and it scrolls.
struct PlainList: View {
    var lifts: [Lift]
    var now: Date
    var marked: Set<UUID>
    var open: (Lift) -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                ForEach(lifts) { lift in
                    if lift.block.isDone || lift.isCurrent {
                        entry(lift).accessibilityElement(children: .ignore)
                            .accessibilityLabel("\(lift.name), \(lift.isCurrent ? "now" : "done"). \(lift.spokenSets)")
                    } else {
                        Button { open(lift) } label: { entry(lift) }.buttonStyle(.plain).accessibilityHint("plays the sample reroute")
                    }
                }
            }
            .frame(width: 370, alignment: .leading)
        }
        .scrollIndicators(.hidden)
        .foregroundStyle(.white)
        .font(MachineType.label(17))
    }

    private func entry(_ lift: Lift) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(lift.name + (lift.hasRecord ? " pr" : ""))
                .foregroundStyle(marked.contains(lift.id) ? .black : .white)
                .background(marked.contains(lift.id) ? .white : .clear)
            if lift.block.isDone {
                Text("done, " + lift.block.sets.compactMap { $0.logged.map { "\($0.reps)" } }.joined(separator: " "))
            } else {
                HStack(alignment: .firstTextBaseline, spacing: 9) {
                    Lamp(station: lift.station, size: 14)
                    Text((lift.isCurrent ? "now, " : "\(Say.clock(lift.startsAt)), ") + "\(lift.stationName) \(lift.stationWord(at: now))")
                }
            }
        }
    }
}

/// Along the row first, then up or down it, the way a machine carries things. Never through a neighbour.
private struct Carriage: ViewModifier, Animatable {
    var progress: Double
    var from: CGPoint
    var to: CGPoint

    var animatableData: AnimatablePair<Double, AnimatablePair<CGPoint.AnimatableData, CGPoint.AnimatableData>> {
        get { AnimatablePair(progress, AnimatablePair(from.animatableData, to.animatableData)) }
        set { (progress, from.animatableData, to.animatableData) = (newValue.first, newValue.second.first, newValue.second.second) }
    }

    func body(content: Content) -> some View {
        content.offset(x: from.x + (to.x - from.x) * Self.part(progress, 0.02, 0.62),
                       y: from.y + (to.y - from.y) * Self.part(progress, 0.42, 0.98))
    }

    static func part(_ value: Double, _ start: Double, _ end: Double) -> Double {
        let t = min(max((value - start) / (end - start), 0), 1)
        return t * t * (3 - 2 * t)
    }
}

private struct NowLine: View {
    var time: String
    var height: Double

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            Rectangle().fill(.white).frame(width: 1.5, height: height)
            Text(time)
                .font(MachineType.label(15, .subheadline))
                .monospacedDigit()
                .foregroundStyle(.white)
                .fixedSize()
                .padding(.trailing, 7)
                .padding(.bottom, 9)
        }
        .frame(width: 1.5, alignment: .trailing)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("now \(time)")
    }
}

/// One lift: its cells, and beside them its name, its station and when it starts.
private struct Track: View {
    var lift: Lift
    var height: Double
    var pointsPerSecond: Double
    var x: (Date) -> Double
    var now: Date
    var nextKind: SetKind
    var isMarked: Bool
    /// How far right this row may write.
    var edge: Double
    var open: () -> Void

    private var isComing: Bool { !lift.block.isDone && !lift.isCurrent }
    private var cellHeight: Double { lift.block.isDone ? 14 : lift.isCurrent ? 22 : 20 }

    var body: some View {
        let lefts = lefts
        ZStack(alignment: .leading) {
            ForEach(Array(lift.block.sets.enumerated()), id: \.element.id) { index, set in
                let isNext = lift.isCurrent && lift.block.sets.firstIndex { $0.logged == nil } == index
                Cell(set: set, kind: isNext ? nextKind : set.kind, station: lift.station, isNext: isNext, digits: min((width - 2.5) * 0.75, 11))
                    .frame(width: width - 2.5, height: cellHeight)
                    .offset(x: lefts[index], y: isComing ? -7 : 0)
            }
            if isComing {
                // Under the first cell, because that is when it starts.
                Text(Say.clock(lift.startsAt))
                    .font(MachineType.label(11, .caption2)).dynamicTypeSize(.large)
                    .monospacedDigit()
                    .foregroundStyle(Color(white: 0.72))
                    .fixedSize()
                    .offset(y: 11)
                    .accessibilityHidden(true)
                label
            }
            if lift.block.isDone {
                HStack(spacing: 5) {
                    Text(lift.name).foregroundStyle(Color(white: 0.72))
                    if lift.hasRecord { Text("pr").foregroundStyle(.white) }
                }
                    .font(MachineType.label(13, .footnote))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(width: max(roomBehind, roomBefore), alignment: roomBehind >= roomBefore ? .leading : .trailing)
                    .offset(x: roomBehind >= roomBefore ? end + 5 : (lefts.first ?? 0) - 5 - roomBefore)
            }
        }
        .frame(height: height)
        .accessibilityElement(children: isComing ? .contain : .ignore)
        .accessibilityLabel(spoken)
    }

    private var width: Double { Workout.setSeconds(lift.block.exercise) * pointsPerSecond }

    /// Where each cell stands, from the start of the lift. A logged set ends when it was logged, and makes room for the one after it.
    /// The rest follow at the planned pace.
    private var lefts: [Double] {
        let origin = x(lift.startsAt), logged = lift.block.sets.compactMap(\.logged?.at)
        var end = Double.infinity
        let done = logged.reversed().map { at in
            end = min(x(at) - origin, end) - width
            return end
        }
        return done.reversed() + (0..<(lift.block.sets.count - logged.count)).map { Double($0) * width }
    }

    private var end: Double { (lefts.last ?? 0) + width }

    private var label: some View {
        Button(action: open) {
            VStack(alignment: isOnRight ? .leading : .trailing, spacing: 1) {
                Text(lift.name)
                    .font(MachineType.label(13, .footnote))
                    .foregroundStyle(isMarked ? .black : .white)
                    .padding(.horizontal, isMarked ? 4 : 0)
                    .background(isMarked ? .white : .clear)
                HStack(spacing: 5) {
                    Lamp(station: lift.station, size: 7)
                    Text("\(lift.stationName) \(lift.stationWord(at: now))")
                }
                .font(MachineType.label(12, .caption))
                .foregroundStyle(Color(white: 0.72))
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            // The now line passes behind the words, not between them.
            .background(.black)
            .frame(width: isOnRight ? 190 : room, alignment: isOnRight ? .leading : .trailing)
            .frame(minHeight: height)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(lift.name), \(lift.stationName) \(lift.stationWord(at: now)), starts \(Say.clock(lift.startsAt))")
        .accessibilityHint("plays the sample reroute")
        .offset(x: isOnRight ? end + 6 : -room - 8)
    }

    /// Between the left edge and the cells. Too little early in the day, so the words go behind the cells instead.
    private var room: Double { x(lift.startsAt) - 8 - Staircase.left }
    /// What a finished lift has for its name on either side of its cells. The name takes the larger.
    private var roomBehind: Double { max(edge - x(lift.startsAt) - end - 5, 0) }
    private var roomBefore: Double { max(x(lift.startsAt) + (lefts.first ?? 0) - 13, 0) }
    private var isOnRight: Bool { room < 130 }

    private var spoken: String {
        "\(lift.name), \(lift.block.sets.count { $0.logged != nil }) of \(lift.block.sets.count) sets done. \(lift.spokenSets)"
    }
}

/// One set. Full height is a working set, half height a warm-up, and a drop set steps down.
private struct Cell: View {
    var set: SessionSet
    var kind: SetKind
    var station: Availability
    var isNext: Bool
    /// Size of the number in it.
    var digits: Double

    var body: some View {
        ZStack {
            CellShape(kind: kind, fill: 1).stroke(outline, lineWidth: isNext ? 2 : 1.25)
            CellShape(kind: kind, fill: set.logged == nil ? 0 : 1).fill(.white)
            if set.logged == nil {
                switch station {
                case .free: EmptyView()
                case .busy: Hatch().stroke(outline, lineWidth: 1.25).clipShape(CellShape(kind: kind, fill: 1))
                case .gone: Strike().stroke(outline, lineWidth: 1.25)
                }
            }
            if let logged = set.logged {
                Text("\(logged.reps)").font(MachineType.label(digits, .caption2)).foregroundStyle(.black).dynamicTypeSize(.large).fixedSize()
            }
        }
        .animation(.spring(duration: 0.12, bounce: 0), value: set.logged != nil)
    }

    private var outline: Color {
        if isNext || set.logged != nil { return .white }
        if case .gone = station { return Color(white: 0.42) }
        return Color(white: 0.66)
    }
}

private nonisolated struct CellShape: Shape {
    var kind: SetKind
    var fill: Double

    var animatableData: Double {
        get { fill }
        set { fill = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let top = kind == .warmup ? rect.midY : rect.minY
        let box = CGRect(x: rect.minX, y: rect.maxY - (rect.maxY - top) * fill, width: rect.width, height: (rect.maxY - top) * fill)
        guard kind == .drop, fill > 0 else { return Path(box) }
        return Path { path in
            path.addLines([CGPoint(x: box.minX, y: box.minY), CGPoint(x: box.midX, y: box.minY), CGPoint(x: box.midX, y: box.midY),
                           CGPoint(x: box.maxX, y: box.midY), CGPoint(x: box.maxX, y: box.maxY), CGPoint(x: box.minX, y: box.maxY)])
            path.closeSubpath()
        }
    }
}

private nonisolated struct Hatch: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            for start in stride(from: rect.minX - rect.height, to: rect.maxX, by: 5) {
                path.move(to: CGPoint(x: start, y: rect.maxY))
                path.addLine(to: CGPoint(x: start + rect.height, y: rect.minY))
            }
        }
    }
}

private nonisolated struct Strike: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.minX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.move(to: CGPoint(x: rect.maxX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        }
    }
}

/// Steady when the station is free, blinking while somebody is on it, dead when it is broken.
struct Lamp: View {
    var station: Availability
    var size: Double
    @Environment(\.accessibilityReduceMotion) private var isCalm

    var body: some View {
        switch station {
        case .free: Circle().fill(.white).frame(width: size, height: size)
        case .busy:
            if isCalm {
                ring(isOn: true)
            } else {
                TimelineView(.periodic(from: .now, by: 0.6)) { ring(isOn: Int($0.date.timeIntervalSinceReferenceDate / 0.6) % 2 == 0) }
            }
        case .gone:
            Strike().stroke(Color(white: 0.72), lineWidth: 1.5).frame(width: size, height: size)
        }
    }

    private func ring(isOn: Bool) -> some View {
        // Never filled: a full lamp means free, even if you only look for a moment.
        Circle().strokeBorder(.white.opacity(isOn ? 1 : 0.2), lineWidth: 1.5).frame(width: size, height: size)
    }
}
