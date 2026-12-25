import Foundation
import SessionCore
import Testing
@testable import ReRack

/// The exact body from docs/CONTRACTS.md.
private let contractHealth = Data(#"{"ok": true, "sarvam_key": true, "server_time": 1798200000.12}"#.utf8)

@MainActor
struct HealthTests {
    @Test func decodesTheContractJSON() throws {
        let health = try Wire.decoder.decode(Health.self, from: contractHealth)
        #expect(health.ok)
        #expect(health.sarvamKey)
        #expect(health.serverTime == Date(timeIntervalSince1970: 1798200000.12))
    }

    @Test func statusFollowsTheHealthAnswer() {
        let time = Date(timeIntervalSince1970: 0)
        #expect(ServerStatus(Health(ok: true, sarvamKey: true, serverTime: time)) == .on)
        #expect(ServerStatus(Health(ok: true, sarvamKey: false, serverTime: time)) == .noKey)
        #expect(ServerStatus(Health(ok: false, sarvamKey: true, serverTime: time)) == .off)
        #expect(ServerStatus(nil) == .off)
    }
}

/// Serialized because the stub's answer is shared.
@Suite(.serialized)
struct ServerClientTests {
    @Test func asksHealthWithAShortTimeoutAndNoCache() async throws {
        StubProtocol.status = 200
        let client = ServerClient(baseURL: URL(string: "http://stub.test")!, session: StubProtocol.session())
        let health = try await client.health()
        #expect(health.sarvamKey)
        let request = try #require(StubProtocol.lastRequest)
        #expect(request.url?.absoluteString == "http://stub.test/health")
        #expect(request.timeoutInterval == 2)
        #expect(request.cachePolicy == .reloadIgnoringLocalCacheData)
    }

    @Test func anErrorStatusThrows() async {
        StubProtocol.status = 503
        let client = ServerClient(baseURL: URL(string: "http://stub.test")!, session: StubProtocol.session())
        await #expect(throws: URLError(.badServerResponse)) { try await client.health() }
    }

    @Test func baseURLComesFromSettingsWithALocalDefault() throws {
        let suite = "ServerClientTests"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.removePersistentDomain(forName: suite)
        #expect(ServerClient.savedURL(defaults).absoluteString == "http://127.0.0.1:8000")
        defaults.set("http://127.0.0.1:8001", forKey: "serverURL")
        #expect(ServerClient.savedURL(defaults).absoluteString == "http://127.0.0.1:8001")
    }
}

/// Answers every request with the contract body and the chosen status, without a network.
private final class StubProtocol: URLProtocol {
    nonisolated(unsafe) static var status = 200
    nonisolated(unsafe) static var lastRequest: URLRequest?

    static func session() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubProtocol.self]
        return URLSession(configuration: configuration)
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    override func startLoading() {
        Self.lastRequest = request
        let response = HTTPURLResponse(url: request.url!, statusCode: Self.status, httpVersion: nil, headerFields: nil)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: contractHealth)
        client?.urlProtocolDidFinishLoading(self)
    }
}
