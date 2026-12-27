public struct TubLabel: Codable, Sendable, Hashable {
    public var product: String
    public var netGrams, servingGrams: Double
    /// Per serving.
    public var proteinGrams: Double
    public var ingredients: String
    public var aminoAmountsListed: Bool

    public init(product: String, netGrams: Double, servingGrams: Double, proteinGrams: Double,
                ingredients: String, aminoAmountsListed: Bool) {
        self.product = product
        self.netGrams = netGrams
        self.servingGrams = servingGrams
        self.proteinGrams = proteinGrams
        self.ingredients = ingredients
        self.aminoAmountsListed = aminoAmountsListed
    }
}

public struct TubVerdict: Sendable, Hashable {
    /// 0 to 100.
    public var proteinPercent: Double
    /// In the whole tub.
    public var scoops: Double
    /// Rupees.
    public var costPer25g: Double
    /// Protein short of the daily target. 0 when there is no gap.
    public var gapGrams: Double
    /// Nil when there is no gap.
    public var scoopsPerDay: Double?
    /// Nil when there is no gap.
    public var daysItLasts: Double?
    public var flags: [String]
    public var needsTub: Bool
}

public enum Tub {
    /// Nil when the numbers cannot belong to a real tub. Nothing is rounded.
    public static func verdict(_ label: TubLabel, priceInr: Double, bodyKg: Double, dailyProteinG: Double,
                               config: Config) -> TubVerdict? {
        guard label.netGrams > 0, label.servingGrams > 0, label.proteinGrams > 0, priceInr > 0, bodyKg > 0, dailyProteinG >= 0,
              label.proteinGrams <= label.servingGrams else { return nil }

        let scoops = label.netGrams / label.servingGrams
        let short = config.tub.proteinGPerKg * bodyKg - dailyProteinG
        // Under a milligram is floating point noise, not a gap.
        let gap = short < 0.001 ? 0 : short
        let scoopsPerDay = gap > 0 ? gap / label.proteinGrams : nil
        return TubVerdict(
            proteinPercent: label.proteinGrams / label.servingGrams * 100,
            scoops: scoops,
            costPer25g: priceInr / (scoops * label.proteinGrams) * 25,
            gapGrams: gap,
            scoopsPerDay: scoopsPerDay,
            daysItLasts: scoopsPerDay.map { scoops / $0 },
            flags: flags(label),
            needsTub: gap > 0
        )
    }

    private static func flags(_ label: TubLabel) -> [String] {
        let words = label.ingredients.lowercased().split { !$0.isLetter }
        var flags = ["Glycine", "Taurine", "Creatine"].filter { words.contains(Substring($0.lowercased())) }
            .map { "\($0) added" }

        let isBlend = zip([""] + words, words).contains { previous, word in
            // "Vitamin B complex" is one vitamin mix, not a protein blend.
            word == "blend" || word == "matrix" || (word == "complex" && previous != "b")
        }
        if isBlend && !label.aminoAmountsListed { flags.append("Blend without amounts") }
        return flags
    }
}
