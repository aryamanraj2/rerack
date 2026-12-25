import Foundation
import Testing
@testable import SessionCore

let repoRoot = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
    .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

func load<T: Decodable>(_ type: T.Type, _ path: String) throws -> T {
    try Wire.decoder.decode(type, from: Data(contentsOf: repoRoot.appending(path: path)))
}

@Test func sharedFilesDecode() throws {
    #expect(try load(Config.self, "data/config.json").platesKg.first == 25)
    let list = try load([Exercise].self, "data/exercises.json")
    #expect(Set(list.map(\.id)).count == list.count)
}

@Test func swiftEnumsMatchTheSharedFile() throws {
    struct Item: Decodable { var id: String }
    struct File: Decodable { var muscles, patterns, stations, loads: [Item] }
    let file = try load(File.self, "data/enums.json")
    #expect(file.muscles.map(\.id) == Muscle.allCases.map(\.rawValue))
    #expect(file.patterns.map(\.id) == Pattern.allCases.map(\.rawValue))
    #expect(file.stations.map(\.id) == Station.allCases.map(\.rawValue))
    #expect(file.loads.map(\.id) == Load.allCases.map(\.rawValue))
}

@Test func savedSessionRoundTrips() throws {
    let bench = try #require(try load([Exercise].self, "data/exercises.json").first)
    let at = Date(timeIntervalSince1970: 1_798_200_000)
    let set = SessionSet(targetReps: 8, targetKg: 80, logged: LoggedSet(kg: 80, reps: 8, at: at))
    let session = Session(name: "Push", startedAt: at, blocks: [
        Block(exercise: bench, sets: [set], restSeconds: 150, supersetId: UUID(), swappedFrom: bench),
    ], avoid: [AvoidTag(pattern: .verticalPress, because: "left shoulder thoda tight hai")])
    #expect(try Wire.decoder.decode(Session.self, from: Wire.encoder.encode(session)) == session)
}

@Test func gymStateExampleInTheContractDecodes() throws {
    let doc = try String(contentsOf: repoRoot.appending(path: "docs/CONTRACTS.md"), encoding: .utf8)
    let start = try #require(doc.range(of: "<!-- gym-state -->\n```json\n"))
    let end = try #require(doc.range(of: "\n```", range: start.upperBound..<doc.endIndex))
    struct Message: Decodable { var type: String; var state: GymState }
    let message = try Wire.decoder.decode(Message.self, from: Data(doc[start.upperBound..<end.lowerBound].utf8))
    #expect(message.type == "state")
    #expect(message.state.stations.first?.station == .bench)
}
