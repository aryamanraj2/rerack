import Foundation

/// A session being rearranged, and the names of the work it lost on the way.
struct Draft {
    var session: Session
    var dropped: [String] = []

    var undoneUnits: [Unit] { Engine.units(of: session.blocks).filter { !$0.isDone } }

    /// Removes the unlogged sets of matching blocks. A block with logged sets stays with those. Returns the names.
    mutating func removeUnlogged(where matches: (Block) -> Bool) -> [String] {
        var names: [String] = []
        session.blocks = session.blocks.compactMap { block in
            guard !block.isDone, matches(block) else { return block }
            names.append(block.exercise.name)
            var block = block
            block.sets.removeAll { $0.logged == nil }
            return block.sets.isEmpty ? nil : block
        }
        return names
    }

    mutating func drop(where matches: (Block) -> Bool) {
        dropped += removeUnlogged(where: matches)
    }

    mutating func dropGone(in gym: GymView) {
        drop { gym.availability(of: $0.exercise, planned: true) == .gone }
    }
}
