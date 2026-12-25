import Foundation
import SessionCore

/// The JSON that ships inside the app. A file that does not load is a build mistake, so it stops the app.
enum Bundled {
    static let config: Config = load("config")
    static let exercises: [Exercise] = load("exercises")

    private static func load<T: Decodable>(_ name: String) -> T {
        guard let url = Bundle.main.url(forResource: name, withExtension: "json") else {
            preconditionFailure("\(name).json is not in the app bundle")
        }
        do {
            return try Wire.decoder.decode(T.self, from: Data(contentsOf: url))
        } catch {
            preconditionFailure("\(name).json did not load: \(error)")
        }
    }
}
