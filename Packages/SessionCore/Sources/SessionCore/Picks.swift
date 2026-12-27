public struct Pick: Sendable, Hashable, Identifiable {
    public var exercise: Exercise
    /// "Usually next", "No triceps yet"
    public var why: String
    public var id: String { exercise.id }
}

public enum Picks {
    /// Up to three, best first. `history` is exercise ids per past workout in the order done, newest workout first.
    public static func next(_ session: Session, gym: GymView, catalog: [Exercise], history: [[String]]) -> [Pick] {
        let inSession = Set(session.blocks.map(\.exercise.id))
        let trained = Set(session.blocks.map(\.exercise.muscle))
        let halfTrained = Set(session.blocks.flatMap(\.exercise.alsoWorks))
        let avoided = Set(session.avoid.map(\.pattern))
        let last = session.blocks.last { $0.sets.contains { $0.logged != nil } }?.exercise.id

        let history = history.filter { !$0.isEmpty }
        let timesDone = history.joined().reduce(into: [:]) { $0[$1, default: 0] += 1 }
        let muscleOf = Dictionary(catalog.map { ($0.id, $0.muscle) }, uniquingKeysWith: { first, _ in first })
        let musclesOfSimilar = history.filter { !inSession.isDisjoint(with: $0) }
            .map { Set($0.compactMap { muscleOf[$0] }) }
        // What followed the last lift, once per workout that had it. With nothing logged, what each workout opened with.
        let followers = if let last {
            history.filter { $0.contains(last) }
                .map { ids in Set(zip(ids, ids.dropFirst()).filter { $0.0 == last }.map(\.1)) }
        } else {
            history.map { Set($0.prefix(1)) }
        }

        // Every part is multiplied by both workout counts and by 5, so ties are exact whole numbers.
        let followed = max(1, followers.count), similar = max(1, musclesOfSimilar.count)
        func score(_ exercise: Exercise) -> (total: Int, why: String) {
            let muscle = exercise.muscle
            let timesNext = followers.count { $0.contains(exercise.id) }
            let usual = 3 * 5 * similar * timesNext
            let missing = if trained.contains(muscle) {
                0
            } else if history.isEmpty {
                (session.blocks.isEmpty ? exercise.pattern.isCompound : halfTrained.contains(muscle)) ? 5 : 0
            } else {
                2 * 5 * followed * musclesOfSimilar.count { $0.contains(muscle) }
            }
            let times = timesDone[exercise.id, default: 0]
            let familiar = followed * similar * min(5, times)

            // A part gives the reason only when its words are true. `max` keeps the first of equal parts.
            let reasons = [
                (part: usual, why: "Usually next", isTrue: timesNext >= 2 && timesNext * 3 >= followers.count),
                (part: missing, why: "No \(muscle.name.lowercased()) yet", isTrue: missing > 0),
                (part: familiar, why: "You do this often", isTrue: times >= 3),
            ]
            let why = reasons.filter(\.isTrue).max { $0.part < $1.part }?.why ?? "Free now"
            return (usual + missing + familiar, why)
        }

        // `sorted` is stable, so equal scores stay in catalog order.
        let ranked = catalog
            .filter {
                !inSession.contains($0.id) && !avoided.contains($0.pattern)
                    && gym.availability(of: $0, planned: false) == .free
            }
            .map { (exercise: $0, score: score($0)) }
            .sorted { $0.score.total > $1.score.total }

        var different: [Pick] = [], lookalikes: [Pick] = []
        for (exercise, score) in ranked {
            let pick = Pick(exercise: exercise, why: score.why)
            if different.contains(where: { $0.exercise.muscle == exercise.muscle && $0.exercise.pattern == exercise.pattern }) {
                lookalikes.append(pick)
            } else {
                different.append(pick)
            }
        }
        return Array((different + lookalikes).prefix(3))
    }
}
