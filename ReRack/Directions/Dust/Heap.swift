import Foundation

/// One grain for each kilo, stacked in columns. A grain that has landed never moves again.
struct Heap: Equatable {
    struct Cell: Hashable {
        var column: Int
        var row: Int
    }

    /// Rows a grain may stand above the column beside it, or the one after that. Sand lies at about 26 degrees.
    static let steepest = 1

    private(set) var heights: [Int]
    /// In the order they landed.
    private(set) var grains: [Cell] = []

    init(columns: Int) { heights = Array(repeating: 0, count: columns) }

    /// Pours grains the way a two digit number sheds them: two low dunes that run into each other.
    mutating func drop(_ count: Int, seed: UInt64) {
        var random = SeededRandom(state: seed)
        let columns = (0..<count).map { index in
            let middle = index % 7 < 3 ? 0.27 : 0.70
            let spread = random.unit() + random.unit() - 1
            return Int((middle + spread * 0.42) * Double(heights.count))
        }
        drop(columns, seed: seed)
    }

    /// Lets one grain fall on each of these columns. Each rolls downhill until the slope holds it.
    mutating func drop(_ columns: [Int], seed: UInt64) {
        var random = SeededRandom(state: seed &+ 1)
        for start in columns {
            var column = min(max(start, 0), heights.count - 1)
            while let lower = lower(than: column, leftFirst: random.unit() < 0.5) { column = lower }
            grains.append(Cell(column: column, row: heights[column]))
            heights[column] += 1
        }
    }

    private func lower(than column: Int, leftFirst: Bool) -> Int? {
        let side = leftFirst ? -1 : 1
        for offset in [side, -side, 2 * side, -2 * side] {
            let next = column + offset
            if heights.indices.contains(next), heights[column] + 1 - heights[next] > Self.steepest { return next }
        }
        return nil
    }
}

/// Sand in a glass: quick at first, slower as the weight above it goes, the last grain on time.
enum Hourglass {
    static func landing(_ grain: Int, of count: Int, over seconds: Double) -> Double {
        seconds * pow(Double(grain + 1) / Double(count), 1.6)
    }
}

/// The same seed gives the same grains on every frame and every launch.
nonisolated struct SeededRandom: RandomNumberGenerator {
    var state: UInt64

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    mutating func unit() -> Double { Double(next() >> 11) / Double(1 << 53) }
}
