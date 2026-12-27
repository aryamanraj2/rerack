import Foundation

public struct PastSet: Sendable, Hashable {
    public var kg: Double?
    public var reps: Int

    public init(kg: Double?, reps: Int) {
        self.kg = kg
        self.reps = reps
    }
}

public enum Targets {
    /// Applies the miss rule to the next unlogged normal set of the block, after `setId` was logged.
    public static func afterLogging(_ setId: UUID, in block: Block, config: Config) -> Block {
        guard let index = block.sets.firstIndex(where: { $0.id == setId }) else { return block }
        let set = block.sets[index]
        guard set.kind == .normal, let logged = set.logged, let kg = logged.kg,
              set.targetReps - logged.reps >= config.targetMiss.reps,
              let next = block.sets[index...].firstIndex(where: { $0.kind == .normal && $0.logged == nil })
        else { return block }

        let lighter = Plates.round(kg * (1 - config.targetMiss.drop), load: block.exercise.load)
        // Rounding can land on the same weight, above it when the logged weight is off the grid, or on nothing.
        guard lighter < kg, lighter > 0 || block.exercise.load == .bodyweight else { return block }
        // A miss never adds weight to a set that was already planned as light.
        if let planned = block.sets[next].targetKg, planned <= lighter { return block }
        var block = block
        block.sets[next].targetKg = lighter
        return block
    }

    /// True when no earlier set had both the weight and the reps. A first ever session has no records.
    public static func isRecord(kg: Double?, reps: Int, history: [PastSet]) -> Bool {
        reps > 0 && !history.isEmpty && !history.contains { ($0.kg ?? 0) >= (kg ?? 0) && $0.reps >= reps }
    }

    /// Fresh sets, prefilled by position from last time.
    public static func prefill(count: Int, reps: Int, lastTime: [PastSet]) -> [SessionSet] {
        (0..<max(0, count)).map { index in
            let past = index < lastTime.count ? lastTime[index] : lastTime.last
            let pastReps = past?.reps ?? 0
            return SessionSet(targetReps: pastReps > 0 ? pastReps : reps, targetKg: past?.kg)
        }
    }
}
