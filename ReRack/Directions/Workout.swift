import Foundation
import SessionCore

/// The sample session while somebody trains with it.
struct Workout: Equatable {
    struct Rest: Equatable {
        var startedAt: Date
        var seconds: Double

        func elapsed(at now: Date) -> Double { min(max(now.timeIntervalSince(startedAt), 0), seconds) }
        func left(at now: Date) -> Double { seconds - elapsed(at: now) }
    }

    private(set) var session: Session
    private(set) var rest: Rest?
    private(set) var kg = 0.0
    private(set) var reps = 0
    private(set) var kind = SetKind.normal
    private(set) var stations: [String: Availability]
    private(set) var isRerouted = false
    /// The times are worked out from here, so they only change when something happens.
    private(set) var plannedAt: Date

    init(session: Session = Sample.session(), stations: [String: Availability] = Sample.stations, at now: Date = Sample.now) {
        self.session = session
        self.stations = stations
        plannedAt = now
        rest = restAfterLastSet
        loadNextSet()
    }

    // MARK: reading

    var current: Block? { session.blocks.first { !$0.isDone } }
    var setIndex: Int? { current?.sets.firstIndex { $0.logged == nil } }
    var isFinished: Bool { current == nil }

    var lastTime: (kg: Double, reps: Int)? {
        guard let current, let setIndex, let sets = Sample.lastTime[current.exercise.id] else { return nil }
        return sets.indices.contains(setIndex) ? sets[setIndex] : nil
    }

    /// The set the rest is for, and the one undo takes back.
    var lastLogged: (exercise: Exercise, set: LoggedSet)? {
        last.flatMap { last in session.blocks[last.block].sets[last.set].logged.map { (session.blocks[last.block].exercise, $0) } }
    }

    private var last: (block: Int, set: Int)? {
        session.blocks.indices.flatMap { block in session.blocks[block].sets.indices.map { (block: block, set: $0) } }
            .filter { session.blocks[$0.block].sets[$0.set].logged != nil }
            .max { at($0) < at($1) }
    }

    private func at(_ place: (block: Int, set: Int)) -> Date { session.blocks[place.block].sets[place.set].logged?.at ?? .distantPast }

    private var restAfterLastSet: Rest? {
        guard !isFinished, let last else { return nil }
        return Rest(startedAt: at(last), seconds: Double(session.blocks[last.block].restSeconds))
    }

    var target: SessionSet? {
        guard let current, let setIndex else { return nil }
        return current.sets[setIndex]
    }

    /// Lifts in the order they will be done, with the time each one starts.
    var lifts: [Lift] {
        var clock = plannedAt
        let isUnderWay = session.blocks.contains { $0.isDone }
        return session.blocks.map { block in
            let logged = block.sets.compactMap(\.logged?.at), isCurrent = block.id == current?.id
            let startsAt = block.isDone ? logged.first ?? clock : clock
            if !block.isDone {
                // Walking over and setting up, unless you are already at it.
                let isSetUp = isCurrent && !(isUnderWay && logged.isEmpty)
                clock += (isSetUp ? 0 : Bundled.config.timing.setupMinutes * 60) + Double(block.remainingSets.count) * Self.setSeconds(block.exercise)
            }
            return Lift(block: block, startsAt: startsAt, endsAt: block.isDone ? logged.last ?? clock : clock,
                        station: stations[block.exercise.id] ?? .free, isCurrent: isCurrent)
        }
    }

    /// For the lists that scroll: what is left first, what is done after it.
    var liftsFromNow: [Lift] { lifts.filter { !$0.block.isDone } + lifts.filter(\.block.isDone) }

    var finishAt: Date { lifts.last?.endsAt ?? plannedAt }
    var minutes: Int { Int(finishAt.timeIntervalSince(session.startedAt) / 60) }

    func lift(_ exerciseId: String) -> Lift? { lifts.first { $0.block.exercise.id == exerciseId } }

    static func setSeconds(_ exercise: Exercise) -> Double {
        let timing = Bundled.config.timing
        return (exercise.pattern.isCompound ? timing.compoundSetMinutes : timing.isolationSetMinutes) * 60
    }

    // MARK: changing

    /// A barbell only takes what the plates can make. A dumbbell can be any weight the gym has, to one place after the point.
    mutating func dial(kg: Double) {
        let load = current?.exercise.load ?? .dumbbell
        let made = load.usesPlates ? load.barKg + ((kg - load.barKg) / load.stepKg).rounded() * load.stepKg : (kg * 10).rounded() / 10
        self.kg = max(made, load.barKg)
    }
    mutating func dial(reps: Int) { self.reps = min(max(reps, 1), 99) }

    /// Working set, warm-up, drop set, and round again.
    mutating func nextKind() {
        kind = switch kind {
        case .normal: .warmup
        case .warmup: .drop
        default: .normal
        }
    }

    /// Logs the set as dialled and returns the kilos it moved.
    @discardableResult
    mutating func log(at now: Date) -> Int {
        guard let block = session.blocks.firstIndex(where: { !$0.isDone }), let setIndex else { return 0 }
        session.blocks[block].sets[setIndex].logged = LoggedSet(kg: kg, reps: reps, at: now)
        session.blocks[block].sets[setIndex].kind = kind
        let kilos = session.blocks[block].exercise.kilos(kg: kg, reps: reps)
        // What you loaded is still on the bar for the next working set.
        let loaded = kind == .normal && !session.blocks[block].isDone ? kg : nil
        plannedAt = now
        loadNextSet()
        if let loaded { kg = loaded }
        rest = restAfterLastSet
        return kilos
    }

    /// Takes back the last set and puts it on the bar again. The rest before it goes on if it is not over.
    mutating func undo(at now: Date) {
        guard let last, let undone = session.blocks[last.block].sets[last.set].logged else { return }
        session.blocks[last.block].sets[last.set].logged = nil
        rest = restAfterLastSet.flatMap { $0.left(at: now) > 0 ? $0 : nil }
        plannedAt = now
        loadNextSet()
        // After a reroute the set may belong to a lift that is not the next one any more.
        if session.blocks[last.block].id == current?.id { (kg, reps) = (undone.kg ?? 0, undone.reps) }
    }

    var canUndo: Bool { last != nil }

    mutating func addRest(_ seconds: Double, at now: Date) {
        guard let rest, rest.left(at: now) + seconds > 0 else { return endRest() }
        // Moving the start keeps the length. Only a rest that would start in the future becomes a longer one.
        let start = rest.startedAt + seconds
        self.rest = Rest(startedAt: min(start, now), seconds: rest.seconds + max(start.timeIntervalSince(now), 0))
    }

    mutating func setRest(elapsed: Double, at now: Date) {
        guard let rest else { return }
        self.rest?.startedAt = now - min(max(elapsed, 0), rest.seconds)
    }

    mutating func endRest() { rest = nil }

    /// Both lifts of the sample reroute are still to do.
    var canReroute: Bool { taken != nil && stepsUp != nil }
    private var taken: Int? { session.blocks.firstIndex { $0.exercise.id == "seated-dumbbell-press" && !$0.isDone } }
    private var stepsUp: Int? { session.blocks.firstIndex { $0.exercise.id == "dumbbell-lateral-raise" && !$0.isDone } }

    /// The bench for the seated press is taken, so the lateral raise goes first. Again puts it back.
    mutating func reroute(at now: Date) {
        guard let taken, let stepsUp else { return }
        let before = current?.id
        session.blocks.swapAt(taken, stepsUp)
        isRerouted.toggle()
        stations["seated-dumbbell-press"] = isRerouted ? .busy(until: now + Bundled.config.timing.occupiedMinutes * 60) : .free
        if current?.id != before { loadNextSet() }
    }

    private mutating func loadNextSet() {
        kind = target?.kind ?? .normal
        kg = target?.targetKg ?? 0
        reps = target?.targetReps ?? 0
    }
}

/// One lift as both screens draw it.
struct Lift: Identifiable, Equatable {
    var block: Block
    var startsAt: Date
    var endsAt: Date
    var station: Availability
    var isCurrent: Bool

    var id: UUID { block.id }
    var name: String { block.exercise.name.lowercased() }

    /// The station that decides, in one word or two.
    var stationName: String { (block.exercise.stations.last ?? .bench).name.lowercased() }

    func stationWord(at now: Date) -> String {
        switch station {
        case .free: "free"
        case .busy(let until) where until <= now: "in use"
        case .busy(let until): "in use, \(Int((until.timeIntervalSince(now) / 60).rounded(.up))) min left"
        case .gone: "broken"
        }
    }

    /// Every logged set in words: "80 kg by 8, a record. 80 kg by 8".
    var spokenSets: String {
        block.sets.enumerated().compactMap { index, set in
            guard let logged = set.logged else { return nil }
            let kind = switch set.kind { case .warmup: "warm-up, "; case .drop: "drop, "; default: "" }
            return kind + "\(Say.kg(logged.kg ?? 0)) kg by \(logged.reps)" + (isRecord(index) ? ", a record" : "")
        }.joined(separator: ". ")
    }

    var hasRecord: Bool { block.sets.indices.contains(where: isRecord) }

    func isRecord(_ set: Int) -> Bool {
        guard let logged = block.sets[set].logged?.kg, let record = Sample.records["\(block.exercise.id) \(set)"] else { return false }
        return logged >= record
    }
}

enum Say {
    /// 30, 27.5, 141.25, with a point everywhere, as it is cast on plates.
    static func kg(_ value: Double) -> String {
        value.formatted(.number.locale(Locale(identifier: "en_US_POSIX")).precision(.fractionLength(0...2)).grouping(.never))
    }

    /// 7:42, without am or pm.
    static func clock(_ date: Date) -> String {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
        let hour = (parts.hour ?? 0) % 12
        return "\(hour == 0 ? 12 : hour):" + String(format: "%02d", parts.minute ?? 0)
    }

    static func countdown(_ seconds: Double) -> String {
        let whole = Int(seconds.rounded(.up))
        return "\(whole / 60):" + String(format: "%02d", whole % 60)
    }
}
