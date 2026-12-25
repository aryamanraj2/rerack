import Foundation
import SessionCore

nonisolated struct Health: Decodable, Sendable {
    var ok: Bool
    var sarvamKey: Bool
    var serverTime: Date
}

/// Talks to the local server. Its async methods run on the caller's actor, so mark heavy work @concurrent.
nonisolated struct ServerClient {
    var baseURL = savedURL(.standard)
    var session = URLSession.shared

    static func savedURL(_ defaults: UserDefaults) -> URL {
        defaults.string(forKey: "serverURL").flatMap { URL(string: $0) } ?? URL(string: "http://127.0.0.1:8000")!
    }

    func health() async throws -> Health {
        // A cached answer would say the server is on after it has stopped.
        let request = URLRequest(url: baseURL.appending(path: "health"),
                                 cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 2)
        let (data, response) = try await session.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return try Wire.decoder.decode(Health.self, from: data)
    }
}
