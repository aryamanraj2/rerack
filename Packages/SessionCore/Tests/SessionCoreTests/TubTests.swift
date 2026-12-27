import Foundation
import Testing
@testable import SessionCore

struct TubTests {
    let config: Config

    init() throws {
        config = try load(Config.self, "data/config.json")
    }

    private func label(net: Double = 1000, serving: Double = 33, protein: Double = 24,
                       ingredients: String = "Whey protein isolate, cocoa", listed: Bool = false) -> TubLabel {
        TubLabel(product: "Whey Gold", netGrams: net, servingGrams: serving, proteinGrams: protein,
                 ingredients: ingredients, aminoAmountsListed: listed)
    }

    private func verdict(_ label: TubLabel, price: Double = 2400, body: Double = 70, daily: Double = 90) -> TubVerdict? {
        Tub.verdict(label, priceInr: price, bodyKg: body, dailyProteinG: daily, config: config)
    }

    @Test func knownTub() throws {
        let v = try #require(verdict(label()))
        #expect(abs(v.proteinPercent - 72.727) < 0.001)
        #expect(abs(v.scoops - 30.303) < 0.001)
        #expect(abs(v.costPer25g - 82.5) < 0.001)
        #expect(abs(v.gapGrams - 22) < 0.001)
        #expect(abs(try #require(v.scoopsPerDay) - 0.917) < 0.001)
        #expect(abs(try #require(v.daysItLasts) - 33.058) < 0.001)
        #expect(v.needsTub)
        #expect(v.flags.isEmpty)
    }

    // At 50 kg the target is exactly 80 g.
    @Test(arguments: [80.0, 150])
    func noGapMeansNoTub(daily: Double) throws {
        let v = try #require(verdict(label(), body: 50, daily: daily))
        #expect(v.gapGrams == 0)
        #expect(!v.needsTub)
        #expect(v.scoopsPerDay == nil)
        #expect(v.daysItLasts == nil)
        #expect(abs(v.costPer25g - 82.5) < 0.001)
    }

    @Test func theTargetComesFromTheConfigAndIsNotRounded() throws {
        var higher = config
        higher.tub.proteinGPerKg = 2
        let v = try #require(Tub.verdict(label(), priceInr: 2400, bodyKg: 70, dailyProteinG: 89.6789, config: higher))
        #expect(abs(v.gapGrams - 50.3211) < 1e-9)
    }

    @Test func floatingPointNoiseIsNotAGap() throws {
        // 1.6 x 63 comes out a hair above 100.8.
        let v = try #require(verdict(label(), body: 63, daily: 100.8))
        #expect(v.gapGrams == 0)
        #expect(!v.needsTub)
        #expect(v.daysItLasts == nil)
    }

    @Test(arguments: [0, -1, .nan] as [Double])
    func aValueNotAboveZeroIsNil(bad: Double) {
        #expect(verdict(label(net: bad)) == nil)
        #expect(verdict(label(serving: bad)) == nil)
        #expect(verdict(label(protein: bad)) == nil)
        #expect(verdict(label(), price: bad) == nil)
        #expect(verdict(label(), body: bad) == nil)
    }

    @Test func dailyProteinCanBeZeroButNotNegative() {
        #expect(verdict(label(), daily: 0)?.gapGrams == 112)
        #expect(verdict(label(), daily: -1) == nil)
        #expect(verdict(label(), daily: .nan) == nil)
    }

    @Test func proteinCannotBeMoreThanTheServing() {
        #expect(verdict(label(serving: 33, protein: 33.1)) == nil)
        #expect(verdict(label(serving: 33, protein: 33))?.proteinPercent == 100)
    }

    @Test(arguments: [
        ("Whey, Glycine, cocoa", ["Glycine added"]),
        ("Whey, L-glycine", ["Glycine added"]),
        ("AMINO ACIDS:GLYCINE.TAURINE", ["Glycine added", "Taurine added"]),
        ("Magnesium glycinate, dimethylglycine", []),
        ("Whey, taurine", ["Taurine added"]),
        ("Homotaurine", []),
        ("Creatine monohydrate (3g)", ["Creatine added"]),
        ("Dicreatine malate", []),
        ("Creatine, taurine, glycine", ["Glycine added", "Taurine added", "Creatine added"]),
        ("", []),
    ])
    func addedAminos(ingredients: String, flags: [String]) {
        #expect(verdict(label(ingredients: ingredients, listed: true))?.flags == flags)
        #expect(verdict(label(ingredients: ingredients, listed: false))?.flags == flags)
    }

    @Test(arguments: [
        ("Protein Blend (whey, casein)", true), ("Amino matrix", true), ("Whey complex", true),
        ("Vitamin B complex", false), ("Vitamin B-Complex", false), ("Whey complex, vitamin B complex", true),
        ("Vitamin B complex blend", true), ("Blended whey", false), ("Whey isolate", false),
    ])
    func blendsNeedAmounts(ingredients: String, isBlend: Bool) {
        #expect(verdict(label(ingredients: ingredients))?.flags == (isBlend ? ["Blend without amounts"] : []))
        #expect(verdict(label(ingredients: ingredients, listed: true))?.flags == [])
    }
}
