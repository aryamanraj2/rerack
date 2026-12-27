import Foundation

/// When one block will be done.
public struct Slot: Sendable, Hashable, Identifiable {
    public var blockId: UUID
    public var startsAt: Date
    public var endsAt: Date
    /// Minutes spent standing around before it starts.
    public var waitMinutes: Double
    public var id: UUID { blockId }
}

/// Rearranges a workout when a station is taken. `Engine+Moves.swift` holds the moves.
public enum Engine {
    public static func timeline(_ session: Session, gym: GymView, config: Config, now: Date) -> [Slot] {
        var slots: [Slot] = []
        var cursor = now
        for unit in units(of: session.blocks) where !unit.isDone {
            let start = max(cursor, unit.freeAt(in: gym) ?? cursor)
            let end = start.adding(minutes: unit.minutes(first: slots.isEmpty, config: config))
            for block in unit.undone {
                slots.append(Slot(blockId: block.id, startsAt: start, endsAt: end,
                                  waitMinutes: start.minutes(since: cursor)))
            }
            cursor = end
        }
        return slots
    }

    public static func finishAt(_ session: Session, gym: GymView, config: Config, now: Date) -> Date {
        timeline(session, gym: gym, config: config, now: now).last?.endsAt ?? now
    }

    /// "Bench free?" Yes.
    public static func stationFreed(_ station: Station, in session: Session) -> Session {
        var units = units(of: session.blocks)
        guard let first = units.firstIndex(where: { !$0.isDone }),
              let freed = units.firstIndex(where: { $0.needs(station) }), freed != first else { return session }
        let unit = units.remove(at: freed)
        units.insert(unit, at: units[first].hasLoggedSet ? first + 1 : first)
        var session = session
        session.blocks = units.flatMap(\.blocks)
        return session
    }

    /// `before`, plus every set logged since.
    public static func undo(_ current: Session, to before: Session) -> Session {
        var result = before
        for block in current.blocks {
            var added: [SessionSet] = []
            for set in block.sets where set.logged != nil {
                if let (b, s) = position(of: set.id, in: result) {
                    result.blocks[b].sets[s].logged = set.logged
                } else {
                    added.append(set)
                }
            }
            guard !added.isEmpty else { continue }
            let old = result.blocks.firstIndex { $0.id == block.id }
            if let old, result.blocks[old].exercise.id == block.exercise.id {
                result.blocks[old].sets += added
                continue
            }
            var kept = block
            kept.sets = added
            kept.supersetId = nil
            // A swapped-in lift can share its block id with the lift it replaced, which is back now.
            if old != nil { kept.id = UUID() }
            let units = units(of: result.blocks)
            let doneBlocks = units.prefix { $0.isDone }.reduce(0) { $0 + $1.blocks.count }
            result.blocks.insert(kept, at: doneBlocks)
        }
        return result
    }

    private static func position(of setId: UUID, in session: Session) -> (block: Int, set: Int)? {
        for (b, block) in session.blocks.enumerated() {
            if let s = block.sets.firstIndex(where: { $0.id == setId }) { return (b, s) }
        }
        return nil
    }

    static func units(of blocks: [Block]) -> [Unit] {
        var units: [Unit] = []
        for block in blocks {
            if let superset = block.supersetId, units.last?.blocks.last?.supersetId == superset {
                units[units.count - 1].blocks.append(block)
            } else {
                units.append(Unit(blocks: [block]))
            }
        }
        return units
    }
}

/// One block, or the neighbouring blocks of one superset. It moves as a whole.
struct Unit {
    var blocks: [Block]

    /// Finished blocks take no time and need no station.
    var undone: [Block] { blocks.filter { !$0.isDone } }
    var isDone: Bool { blocks.allSatisfy(\.isDone) }
    var hasLoggedSet: Bool { blocks.contains { $0.sets.contains { $0.logged != nil } } }

    func contains(_ blockId: UUID) -> Bool { blocks.contains { $0.id == blockId } }

    func needs(_ station: Station) -> Bool { undone.contains { $0.exercise.stations.contains(station) } }

    /// When all its stations are free: the distant past if they already are, nil if one is gone.
    func freeAt(in gym: GymView) -> Date? {
        var latest = Date.distantPast
        for block in undone {
            switch gym.availability(of: block.exercise, planned: true) {
            case .free: break
            case .busy(let until): latest = max(latest, until)
            case .gone: return nil
            }
        }
        return latest
    }

    /// `first`: nothing undone comes before it. If it also has a logged set, it is set up already.
    func minutes(first: Bool, config: Config) -> Double {
        let setup = first && hasLoggedSet ? 0 : config.timing.setupMinutes
        return undone.reduce(0) { total, block in
            block.remainingSets.reduce(total + setup) { sum, set in
                let isLong = block.exercise.pattern.isCompound && set.kind != .warmup
                return sum + (isLong ? config.timing.compoundSetMinutes : config.timing.isolationSetMinutes)
            }
        }
    }

    func overlap(with other: Unit) -> Double {
        undone.flatMap { a in other.undone.map { a.exercise.fatigueOverlap(on: $0.exercise) } }.max() ?? 0
    }
}

extension Exercise {
    /// 0 to 1: how much of this lift's work lands on muscles the other one needs.
    func fatigueOverlap(on other: Exercise) -> Double {
        func weight(_ muscle: Muscle, in exercise: Exercise) -> Double {
            if exercise.muscle == muscle { return 1 }
            return exercise.alsoWorks.contains(muscle) ? 0.5 : 0
        }
        return min(1, Set([muscle] + alsoWorks).reduce(0) { $0 + weight($1, in: self) * weight($1, in: other) })
    }
}
