import Foundation

extension Engine {
    /// Ranked best first, at most config.prism.maxMoves, never empty.
    public static func moves(_ session: Session, taken station: Station, reason: TakenReason, gym: GymView,
                             catalog: [Exercise], lastKg: [String: Double], config: Config, now: Date) -> [Move] {
        var base = Draft(session: session)
        let avoided = Set(session.avoid.map(\.pattern))
        base.drop { avoided.contains($0.exercise.pattern) }
        let reroute = Reroute(station: station, reason: reason, gymBefore: gym,
                              gym: gym.marking(station, reason, now: now, config: config),
                              catalog: catalog, lastKg: lastKg, config: config, now: now,
                              plannedFinish: finishAt(session, gym: gym, config: config, now: now), base: base)
        return Array(reroute.ranked().prefix(config.prism.maxMoves))
    }
}

/// One tap on a Taken button, and every move that answers it.
struct Reroute {
    let station: Station
    let reason: TakenReason
    let gymBefore: GymView
    /// The gym with the taken station marked.
    let gym: GymView
    let catalog: [Exercise]
    let lastKg: [String: Double]
    let config: Config
    let now: Date
    let plannedFinish: Date
    /// The session without the work my avoid tags rule out.
    let base: Draft

    func ranked() -> [Move] {
        guard let blocked = base.session.blocks.first(where: isAffected) else { return [keepOrder()] }
        var doable = base
        doable.dropGone(in: gymBefore)
        let isLast = doable.undoneUnits.allSatisfy { $0.contains(blocked.id) }

        let swaps = candidates(for: blocked.exercise, used: Set(base.session.blocks.map(\.exercise.id)))
            .prefix(3).compactMap { swap(blocked, to: $0) }
        let best = swaps.first
        let finish = isLast ? finish() : nil
        let shuffle = shuffle(blocked)
        let wait = reason == .broken ? nil : wait(blocked, canStart: shuffle != nil)
        let first: [Move?] = switch reason {
        case .occupied where isLast: [best, split(blocked), wait, finish]
        case .occupied: [shuffle, wait, best, split(blocked), finish]
        case .queue: [split(blocked), best, shuffle, wait, finish]
        case .broken: [best, skip(blocked), finish]
        }
        let moves = first.compactMap(\.self) + swaps.dropFirst()
        return moves.isEmpty ? [self.finish()] : moves
    }

    private func isAffected(_ block: Block) -> Bool {
        !block.isDone && block.exercise.stations.contains(station)
    }

    // MARK: The moves

    private func keepOrder() -> Move {
        var draft = base
        draft.dropGone(in: gym)
        return move("shuffle", .shuffle, "Keep the order", "Keep the order. Nothing left needs \(station.name).", draft)
    }

    /// Nil when nothing that is left can start now.
    private func shuffle(_ blocked: Block) -> Move? {
        var kept = base
        kept.dropGone(in: gym)
        var draft = kept
        arrange(&draft)
        guard draft.undoneUnits.contains(where: { waitMinutes($0) <= config.timing.setupMinutes }),
              let first = draft.undoneUnits.first?.undone.first else { return nil }
        let newOrder = draft.undoneUnits.flatMap(\.undone).map(\.id)
        let oldOrder = kept.undoneUnits.flatMap(\.undone).map(\.id).filter(newOrder.contains)
        guard newOrder.contains(blocked.id) else {
            let next = newOrder == oldOrder ? "" : " " + startText(blocked, draft)
            return move("shuffle", .shuffle, "Leave out \(blocked.exercise.name)", leaveOutText(blocked) + next, draft,
                        alreadyNamed: blocked.exercise.name)
        }
        if newOrder == oldOrder {
            return move("shuffle", .shuffle, "Keep the order", keepOrderText(blocked, draft), draft)
        }
        return move("shuffle", .shuffle, "Do \(first.exercise.name) first", startText(blocked, draft), draft,
                    fatigue: fatigueText(blocked, draft))
    }

    private func wait(_ blocked: Block, canStart: Bool) -> Move? {
        var draft = base
        draft.dropGone(in: gym)
        if canStart {
            trim(&draft)
            guard let first = draft.undoneUnits.first, first.contains(blocked.id),
                  waitMinutes(first) <= config.timing.occupiedMinutes else { return nil }
        } else {
            // The time limit can trim the lift at the front. Then the next soonest one goes there.
            var front: UUID?
            while let soonest = draft.undoneUnits.min(by: { waitMinutes($0) < waitMinutes($1) }),
                  soonest.blocks[0].id != front {
                front = soonest.blocks[0].id
                moveToFront(soonest, in: &draft)
                trim(&draft)
            }
        }
        guard let first = draft.undoneUnits.first, waitMinutes(first) > 0 else { return nil }
        let minutes = Int(waitMinutes(first).rounded(.up))
        return move("wait", .wait, "Wait about \(minutes) min",
                    "Stand and wait about \(count(minutes)) for \(stationHoldingUp(first).name).", draft)
    }

    private func moveToFront(_ unit: Unit, in draft: inout Draft) {
        let front = draft.session.blocks.firstIndex { $0.id == draft.undoneUnits.first?.blocks.first?.id } ?? 0
        draft.session.blocks.removeAll { unit.contains($0.id) }
        draft.session.blocks.insert(contentsOf: unit.blocks, at: front)
    }

    private func split(_ blocked: Block) -> Move? {
        var draft = base
        draft.dropGone(in: gym)
        guard let unit = draft.undoneUnits.first(where: { $0.contains(blocked.id) }),
              unit.undone.contains(where: { !isAffected($0) }),
              let slot = slots(draft).first(where: { $0.blockId == blocked.id }),
              slot.waitMinutes > config.timing.workInMaxWaitMinutes else { return nil }
        for i in draft.session.blocks.indices where unit.contains(draft.session.blocks[i].id) {
            draft.session.blocks[i].supersetId = nil
        }
        arrange(&draft)
        guard !draft.undoneUnits.isEmpty else { return nil }
        return move("split", .split, "Split the superset", "Split the superset. " + startText(blocked, draft), draft,
                    fatigue: fatigueText(blocked, draft))
    }

    private func skip(_ blocked: Block) -> Move? {
        var draft = base
        let names = draft.removeUnlogged(where: isAffected)
        arrange(&draft)
        guard let next = draft.undoneUnits.first?.undone.first, let slot = slots(draft).first else { return nil }
        return move("skip", .skip, "Skip \(blocked.exercise.name) today",
                    "Leave out \(names.joined(separator: ", ")) today and go on with \(next.exercise.name)\(delayText(slot)).", draft)
    }

    private func finish() -> Move {
        var draft = base
        let names = draft.removeUnlogged { _ in true }
        return move("finish", .finish, "Finish here",
                    "Stop the workout here and leave out \(names.joined(separator: ", ")).", draft)
    }

    // MARK: Swapping

    private func swap(_ blocked: Block, to exercise: Exercise) -> Move? {
        var draft = base
        guard let newId = replace(blocked, with: exercise, in: &draft) else { return nil }
        var others: [(new: String, old: String)] = []
        if reason == .broken {
            var used = Set(draft.session.blocks.map(\.exercise.id)).union([blocked.exercise.id])
            for other in base.session.blocks where other.id != blocked.id && isAffected(other) {
                if let next = candidates(for: other.exercise, used: used).first,
                   replace(other, with: next, in: &draft) != nil {
                    used.insert(next.id)
                    others.append((next.name, other.exercise.name))
                } else {
                    draft.drop { $0.id == other.id }
                }
            }
        }
        arrange(&draft)
        // The time limit can trim a new lift away again. Then what I lost is the lift it stood in for.
        var also = ""
        for (new, old) in others {
            if let i = draft.dropped.firstIndex(of: new) {
                draft.dropped[i] = old
            } else {
                also += " Also \(new) instead of \(old)."
            }
        }
        guard let slot = slots(draft).first(where: { $0.blockId == newId }) else { return nil }
        let delay = delayText(slot)
        let movement = exercise.pattern == blocked.exercise.pattern ? "same" : "different"
        let isNew = lastKg[exercise.id] == nil ? " Never done before." : ""
        return move("swap:\(exercise.id)", .swap, "Swap to \(exercise.name)",
                    "Do \(exercise.name)\(delay.isEmpty ? " now" : delay) instead of \(blocked.exercise.name). "
                        + "Same muscle, \(movement) movement.\(isNew)\(also)", draft)
    }

    /// Returns the id of the block that holds the new lift, or nil when only warm-up sets were left to move.
    private func replace(_ old: Block, with exercise: Exercise, in draft: inout Draft) -> UUID? {
        let isStarted = old.sets.contains { $0.logged != nil }
        let moving = old.remainingSets.filter { !isStarted || $0.kind != .warmup }
        guard !moving.isEmpty, let i = draft.session.blocks.firstIndex(where: { $0.id == old.id }) else { return nil }
        // New set ids: a set logged on the new lift must never count for the old one after Undo.
        let sets = moving.map { set in
            // The last weight is a working weight, so lighter kinds of set stay blank.
            let isWorkingSet = set.kind != .warmup && set.kind != .drop
            return SessionSet(kind: set.kind, targetReps: set.targetReps, targetKg: isWorkingSet ? lastKg[exercise.id] : nil)
        }
        let rest = exercise.pattern.isCompound ? config.rest.compoundSeconds : config.rest.isolationSeconds
        let new = Block(id: isStarted ? UUID() : old.id, exercise: exercise, sets: sets, restSeconds: rest,
                        supersetId: old.supersetId, swappedFrom: old.exercise)
        if isStarted {
            draft.session.blocks[i].sets.removeAll { $0.logged == nil }
            draft.session.blocks.insert(new, at: i + 1)
        } else {
            draft.session.blocks[i] = new
        }
        return new.id
    }

    /// Free lifts for the same muscle, closest first.
    private func candidates(for old: Exercise, used: Set<String>) -> [Exercise] {
        let avoided = Set(base.session.avoid.map(\.pattern))
        func rank(_ new: Exercise) -> (Int, Int, Int, Int, String) {
            (new.pattern == old.pattern ? 0 : 1, lastKg[new.id] == nil ? 1 : 0,
             -Set(new.alsoWorks).intersection(old.alsoWorks).count, new.load == old.load ? 0 : 1, new.id)
        }
        return catalog.filter {
            $0.muscle == old.muscle && !used.contains($0.id) && !avoided.contains($0.pattern)
                && gym.availability(of: $0, planned: false) == .free
        }.sorted { rank($0) < rank($1) }
    }

    // MARK: Ordering

    private func arrange(_ draft: inout Draft) {
        draft.dropGone(in: gym)
        var before: Int
        // A cut can remove the work that filled a wait, so what is left is ordered again.
        repeat {
            before = draft.dropped.count
            order(&draft)
            trim(&draft)
        } while draft.dropped.count > before
    }

    /// Keeps the session order, but fills a wait with work that is free and tires the waiting lift least.
    private func order(_ draft: inout Draft) {
        let units = Engine.units(of: draft.session.blocks)
        var placed = units.filter(\.isDone)
        var waiting = units.filter { !$0.isDone }
        var cursor = now
        var isFirst = true
        while let next = waiting.first {
            let freeAt = waiting.map { $0.freeAt(in: gym) ?? .distantPast }
            var pick = 0
            if freeAt[0] > cursor.adding(minutes: config.timing.setupMinutes) {
                let fillers = waiting.indices.filter { freeAt[$0] <= cursor }
                pick = fillers.min { waiting[$0].overlap(with: next) < waiting[$1].overlap(with: next) }
                    ?? waiting.indices.min { freeAt[$0] < freeAt[$1] } ?? 0
            }
            let unit = waiting.remove(at: pick)
            cursor = max(cursor, freeAt[pick]).adding(minutes: unit.minutes(first: isFirst, config: config))
            isFirst = false
            placed.append(unit)
        }
        draft.session.blocks = placed.flatMap(\.blocks)
    }

    /// Cuts isolation work from the end until the session fits my time.
    private func trim(_ draft: inout Draft) {
        guard let limit = draft.session.timeLimitMinutes else { return }
        let deadline = draft.session.startedAt.adding(minutes: Double(limit))
        while Engine.finishAt(draft.session, gym: gym, config: config, now: now) > deadline,
              let last = draft.session.blocks.last(where: { !$0.isDone && !$0.exercise.pattern.isCompound }) {
            draft.drop { $0.id == last.id }
        }
    }

    /// How long I would stand around if this were next.
    private func waitMinutes(_ unit: Unit) -> Double {
        max(0, (unit.freeAt(in: gym) ?? now).minutes(since: now))
    }

    func slots(_ draft: Draft) -> [Slot] {
        Engine.timeline(draft.session, gym: gym, config: config, now: now)
    }
}
