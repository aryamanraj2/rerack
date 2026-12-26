import CoreGraphics
import Foundation

/// Cuts a word or a number into exactly as many crumbs as it has kilos.
enum Crumbs {
    struct Crumb: Equatable {
        /// Middle of the crumb, in points from the mask's corner.
        var center: CGPoint
        var side: Double
        /// It is one of the extra ones, and joins the crumb after it.
        var joins = false
    }

    /// `mask` holds one byte a pixel. The crumbs come from the top down, a little out of line.
    static func cut(_ mask: [UInt8], width: Int, scale: Double, into count: Int, seed: UInt64) -> [Crumb] {
        guard count > 0, width > 0, mask.contains(where: { $0 > 40 }) else { return [] }
        let table = InkTable(mask, width: width)
        // The largest square that still gives every kilo its own crumb.
        var small = 0.5, large = 60.0
        for _ in 0..<14 {
            let middle = (small + large) / 2
            if table.squares(side: middle).count >= count { small = middle } else { large = middle }
        }
        let squares = table.squares(side: small)
        guard squares.count >= count else { return [] }
        var random = SeededRandom(state: seed)
        let ordered = squares.map { (place: $0, rank: $0.y + (random.unit() - 0.5) * small * 5) }.sorted { $0.rank < $1.rank }
        // There are nearly always a few too many. Spread evenly, each of those joins a neighbour. Never the last one.
        return ordered.enumerated().map { index, square in
            let isKilo = (index + 1) * count / ordered.count > index * count / ordered.count
            return Crumb(center: CGPoint(x: square.place.x / scale, y: square.place.y / scale), side: small / scale, joins: !isKilo)
        }
    }

    /// Sums of ink, so any square can be measured in one step.
    private struct InkTable {
        let width: Int, height: Int
        private var sums: [Int32]

        init(_ mask: [UInt8], width: Int) {
            self.width = width
            height = mask.count / width
            sums = [Int32](repeating: 0, count: (width + 1) * (height + 1))
            for y in 0..<height {
                var row: Int32 = 0
                for x in 0..<width {
                    row += mask[y * width + x] > 24 ? 1 : 0
                    sums[(y + 1) * (width + 1) + x + 1] = sums[y * (width + 1) + x + 1] + row
                }
            }
        }

        /// Middles of the squares that hold any ink.
        func squares(side: Double) -> [CGPoint] {
            var result: [CGPoint] = []
            let columns = Int((Double(width) / side).rounded(.up)), rows = Int((Double(height) / side).rounded(.up))
            for row in 0..<rows {
                let top = Int(Double(row) * side), bottom = min(Int(Double(row + 1) * side), height)
                guard bottom > top else { continue }
                for column in 0..<columns {
                    let left = Int(Double(column) * side), right = min(Int(Double(column + 1) * side), width)
                    guard right > left else { continue }
                    let ink = sums[bottom * (width + 1) + right] - sums[top * (width + 1) + right]
                        - sums[bottom * (width + 1) + left] + sums[top * (width + 1) + left]
                    if ink > 0 { result.append(CGPoint(x: (Double(column) + 0.5) * side, y: (Double(row) + 0.5) * side)) }
                }
            }
            return result
        }
    }
}
