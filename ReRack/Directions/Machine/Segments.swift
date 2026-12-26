import SwiftUI

/// Numbers cut from bar stock: square blocks, one saw cut apart. Whatever part of `ghost` is not covered by `text` stays visible
/// as an empty block, the way a set still to come is an empty cell. A dim one would read as part of the number.
struct Segments: View {
    var text: String
    var ghost = ""
    /// Digits in front of the point, so a number that grows never moves its neighbours.
    var slots = 2
    var fractionSlot = false
    var digit = Self.digit
    var weight = 17.0
    /// For a number that never changes: a 1 takes only the room it needs.
    var isSet = false

    static let digit = CGSize(width: 56, height: 104)
    static let gap = 11.0
    static let lit = Color(white: 1), unlit = Color(white: 0.40)

    static func width(slots: Int, fraction: Bool, digit: CGSize) -> Double {
        Double(slots) * digit.width + Double(slots - 1) * gap + (fraction ? digit.width * 0.62 + gap + 10 : 0)
    }

    var body: some View {
        Canvas { context, _ in
            let now = Self.split(text, slots: slots), then = Self.split(ghost, slots: slots)
            var spare = 0.0
            for slot in 0..<slots {
                if isSet, now.whole[slot] == 1 { spare += digit.width - weight }
                let x = Double(slot) * (digit.width + Self.gap) - spare
                draw(now.whole[slot], over: then.whole[slot], in: CGRect(origin: CGPoint(x: x, y: 0), size: digit), weight: weight, context)
            }
            guard fractionSlot else { return }
            let small = CGSize(width: digit.width * 0.62, height: digit.height * 0.58)
            let x = Double(slots) * (digit.width + Self.gap)
            let point = CGRect(x: x - 2, y: digit.height - 9, width: 9, height: 9)
            if now.tenth != nil || then.tenth != nil {
                if now.tenth == nil { hollow(point, context) } else { context.fill(Path(point), with: .color(Self.lit)) }
            }
            draw(now.tenth, over: then.tenth, in: CGRect(origin: CGPoint(x: x + 10, y: digit.height - small.height), size: small),
                 weight: weight * 0.62, context)
        }
        .frame(width: Self.width(slots: slots, fraction: fractionSlot, digit: digit)
               - (isSet ? Double(text.count { $0 == "1" }) * (digit.width - weight) : 0), height: digit.height)
        .accessibilityHidden(true)
    }

    private func draw(_ digit: Int?, over ghost: Int?, in box: CGRect, weight: Double, _ context: GraphicsContext) {
        if let ghost { for block in Self.blocks(ghost, in: box, weight: weight) { hollow(block, context) } }
        guard let digit else { return }
        let blocks = Self.blocks(digit, in: box, weight: weight), cut = Self.cut(weight)
        for block in blocks { context.fill(Path(block.insetBy(dx: -cut, dy: -cut)), with: .color(.black)) }
        for block in blocks { context.fill(Path(block), with: .color(Self.lit)) }
    }

    private func hollow(_ block: CGRect, _ context: GraphicsContext) {
        context.stroke(Path(block.insetBy(dx: 0.5, dy: 0.5)), with: .color(Self.unlit), lineWidth: 1)
    }

    private static func cut(_ weight: Double) -> Double { max(weight * 0.11, 1) }

    /// Bits: top, upper right, lower right, bottom, lower left, upper left, middle.
    private static let map = [0b0111111, 0b0000110, 0b1011011, 0b1001111, 0b1100110, 0b1101101, 0b1111101, 0b0000111, 0b1111111, 0b1101111]

    /// The uprights own the corners. A bar runs out to the edge wherever there is no upright to meet.
    private static func blocks(_ digit: Int, in box: CGRect, weight t: Double) -> [CGRect] {
        let bits = map[digit], cut = cut(t)
        func on(_ bit: Int) -> Bool { bits & (1 << bit) != 0 }
        let (l, r, mid) = (box.minX, box.maxX, box.midY)
        var blocks: [CGRect] = []
        func bar(_ y: Double, left: Bool, right: Bool, short: Double = 0) {
            let from = left ? l + t + cut : l + short, to = right ? r - t - cut : r
            blocks.append(CGRect(x: from, y: y, width: to - from, height: t))
        }
        func upright(_ x: Double, upper: Bool, lower: Bool) {
            if upper {
                let end = lower ? mid - cut / 2 : mid + t / 2
                blocks.append(CGRect(x: x, y: box.minY, width: t, height: end - box.minY))
            }
            if lower {
                let start = upper ? mid + cut / 2 : mid - t / 2
                blocks.append(CGRect(x: x, y: start, width: t, height: box.maxY - start))
            }
        }
        if on(0) { bar(box.minY, left: on(5), right: on(1)) }
        if on(6) { bar(mid - t / 2, left: on(5) || on(4), right: on(1) || on(2), short: t * 0.6) }
        if on(3) { bar(box.maxY - t, left: on(4), right: on(2)) }
        upright(l, upper: on(5), lower: on(4))
        upright(r - t, upper: on(1), lower: on(2))
        return blocks
    }

    private static func split(_ text: String, slots: Int) -> (whole: [Int?], tenth: Int?) {
        let parts = text.split(separator: ".")
        let digits = (parts.first ?? "").compactMap(\.wholeNumberValue).suffix(slots)
        let whole = Array(repeating: Int?.none, count: slots - digits.count) + digits.map { Optional($0) }
        return (whole, parts.count > 1 ? parts[1].first?.wholeNumberValue : nil)
    }
}
