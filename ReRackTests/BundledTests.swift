import Foundation
import Testing
@testable import ReRack

@MainActor
struct BundledTests {
    @Test(arguments: ["enums", "config", "exercises", "seed"])
    func sharedFileIsInTheApp(name: String) {
        #expect(Bundle.main.url(forResource: name, withExtension: "json") != nil)
    }

    @Test func configAndExercisesLoad() {
        #expect(Bundled.config.rest.compoundSeconds == 150)
        #expect(Bundled.config.tub.proteinGPerKg == 1.6)
        #expect(Bundled.exercises.contains { $0.id == "bench-press" })
    }
}
