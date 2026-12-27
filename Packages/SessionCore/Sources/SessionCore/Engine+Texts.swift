import Foundation

/// The words a move is described with. Prism reads them to choose.
extension Reroute {
    /// `alreadyNamed`: a dropped lift that `what` speaks about, so "Drops" does not repeat it.
    func move(_ id: String, _ kind: MoveKind, _ title: String, _ what: String, _ draft: Draft,
              fatigue: String? = nil, alreadyNamed: String? = nil) -> Move {
        let slots = slots(draft)
        let finishAt = slots.last?.endsAt ?? now
        let unnamed = draft.dropped.filter { $0 != alreadyNamed }
        let drops = unnamed.isEmpty ? nil : "Drops \(unnamed.joined(separator: ", "))."
        // A wait move already says this in its own words.
        let standing = kind == .wait ? nil : slots.first.flatMap(standingText)
        return Move(id: id, kind: kind, title: title,
                    when: [what, standing, finishText(finishAt), fatigue, drops].compactMap(\.self).joined(separator: " "),
                    session: draft.session, finishAt: finishAt, dropped: draft.dropped)
    }

    func count(_ minutes: Int) -> String { minutes == 1 ? "1 minute" : "\(minutes) minutes" }

    private func standingText(_ first: Slot) -> String? {
        guard first.waitMinutes > config.timing.setupMinutes else { return nil }
        return "You stand and wait about \(count(Int(first.waitMinutes.rounded()))) first."
    }

    /// " in about 20 minutes", or nothing when it starts now.
    func delayText(_ slot: Slot) -> String {
        let minutes = Int(slot.startsAt.minutes(since: now).rounded())
        return minutes == 0 ? "" : " in about \(count(minutes))"
    }

    /// The blocked lift is gone from the result: a second station it needs is broken, or time ran out.
    func leaveOutText(_ blocked: Block) -> String {
        let broken = blocked.exercise.stations.first { gym.stations[$0] == .gone }
        let why = broken.map { "\($0.name) is broken" } ?? "it no longer fits your time"
        return "Leave out \(blocked.exercise.name), \(why)."
    }

    private func finishText(_ finishAt: Date) -> String {
        let late = Int(finishAt.minutes(since: plannedFinish).rounded())
        if late == 0 { return "Finishes on time." }
        return "Finishes \(count(abs(late))) \(late > 0 ? "later" : "earlier") than planned."
    }

    /// "Do Dumbbell Lateral Raise now and Bench Press in about 10 minutes."
    func startText(_ blocked: Block, _ draft: Draft) -> String {
        let slots = slots(draft)
        let later = slots.first { $0.blockId == blocked.id }
        var shown = [slots.first, later].compactMap(\.self)
        // Both halves of a superset start together, so naming the blocked one is enough.
        if let later, later.startsAt == slots.first?.startsAt { shown = [later] }
        let parts = shown.map { slot in
            let name = draft.session.blocks.first { $0.id == slot.blockId }?.exercise.name ?? ""
            let delay = delayText(slot)
            return name + (delay.isEmpty ? " now" : delay)
        }
        return "Do \(parts.joined(separator: " and "))."
    }

    func keepOrderText(_ blocked: Block, _ draft: Draft) -> String {
        let slots = slots(draft)
        guard let slot = slots.first(where: { $0.blockId == blocked.id }),
              let unit = draft.undoneUnits.first(where: { $0.contains(blocked.id) })
        else { return "Keep the order." }
        let minutes = Int(slot.waitMinutes.rounded())
        let name = stationHoldingUp(unit).name
        return minutes == 0 ? "Keep the order. \(name) should be free by then."
            : "Keep the order and wait about \(count(minutes)) for \(name)."
    }

    /// What the blocked lift loses to work that used to come after it and now comes before.
    func fatigueText(_ blocked: Block, _ draft: Draft) -> String? {
        let after = Set(base.session.blocks.drop { $0.id != blocked.id }.map(\.id))
        let loss = draft.session.blocks.prefix { $0.id != blocked.id }.filter { after.contains($0.id) }
            .reduce(0) { sum, block in
                sum + Double(block.remainingSets.count) * config.fatigue.perSet
                    * block.exercise.fatigueOverlap(on: blocked.exercise)
            }
        let percent = min(loss, config.fatigue.cap) * 100
        guard percent >= 1, draft.session.blocks.contains(where: { $0.id == blocked.id && !$0.isDone }) else { return nil }
        return "\(blocked.exercise.name) loses about \(Int(percent.rounded()))% to fatigue."
    }

    /// The station in this unit that frees up last.
    func stationHoldingUp(_ unit: Unit) -> Station {
        func freeAt(_ station: Station) -> Date {
            if case .busy(let until) = gym.stations[station] { until } else { .distantPast }
        }
        return unit.undone.flatMap(\.exercise.stations).max { freeAt($0) < freeAt($1) } ?? station
    }
}
