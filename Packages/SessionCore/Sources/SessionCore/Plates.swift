public struct PlateChange: Sendable, Hashable {
    /// Per side, heaviest first.
    public var add: [Double]
    /// Per side, heaviest first.
    public var remove: [Double]
    /// Per side after the change, heaviest first.
    public var result: [Double]
}

public enum Plates {
    public static func perSide(total: Double, barKg: Double, plates: [Double]) -> [Double]? {
        guard let side = sideQuarters(total: total, barKg: barKg) else { return nil }
        return fill(side, with: sizes(plates))?.map(kilos)
    }

    public static func change(on current: [Double], to total: Double, barKg: Double, plates: [Double]) -> PlateChange? {
        guard let side = sideQuarters(total: total, barKg: barKg) else { return nil }
        let on = current.compactMap(quarters)
        guard on.count == current.count else { return nil }

        // Every way to take plates off. Equal plates are counted, not told apart, which keeps the list short.
        var removals: [[Int]] = [[]]
        for plate in Set(on).sorted(by: >) {
            let count = on.count { $0 == plate }
            removals = removals.flatMap { some in (0...count).map { some + Array(repeating: plate, count: $0) } }
        }

        let sizes = sizes(plates)
        let loaded = on.reduce(0, +)
        let options = removals.compactMap { remove in
            fill(side - loaded + remove.reduce(0, +), with: sizes).map { (add: $0, remove: remove) }
        }
        guard let best = options.min(by: { cost($0.add + $0.remove) < cost($1.add + $1.remove) }) else { return nil }

        var result = on
        for plate in best.remove {
            if let index = result.firstIndex(of: plate) { result.remove(at: index) }
        }
        result = (result + best.add).sorted(by: >)
        return PlateChange(add: best.add.map(kilos), remove: best.remove.map(kilos), result: result.map(kilos))
    }

    /// The closest weight this kind of load can make. A tie goes down.
    public static func round(_ kg: Double, load: Load) -> Double {
        guard load.stepKg > 0 else { return kg }
        // Whole grams first, so 47.500000000000007 is still a tie.
        let grams = ((kg - load.barKg) * 1000).rounded()
        let steps = (grams / (load.stepKg * 1000) - 0.5).rounded(.up)
        return load.barKg + max(0, steps) * load.stepKg
    }

    /// Fewest plates, then fewest kilos.
    private static func cost(_ moved: [Int]) -> (Int, Int) { (moved.count, moved.reduce(0, +)) }

    private static func quarters(_ kg: Double) -> Int? { Int(exactly: kg * 4) }
    private static func kilos(_ quarters: Int) -> Double { Double(quarters) / 4 }

    private static func sizes(_ plates: [Double]) -> [Int] {
        plates.compactMap(quarters).filter { $0 > 0 }.sorted(by: >)
    }

    private static func sideQuarters(total: Double, barKg: Double) -> Int? {
        // No bar holds more than a tonne, and a mistyped total must not build a huge list of plates.
        guard total <= 1000, let both = quarters(total - barKg), both >= 0, both.isMultiple(of: 2) else { return nil }
        return both / 2
    }

    // ponytail: greedy is right while the sizes nest like 25 to 1.25 do. A gym with only 20s and 15s needs a real search.
    private static func fill(_ target: Int, with sizes: [Int]) -> [Int]? {
        guard target >= 0 else { return nil }
        var left = target
        var used: [Int] = []
        for size in sizes {
            used += Array(repeating: size, count: left / size)
            left %= size
        }
        return left == 0 ? used : nil
    }
}
