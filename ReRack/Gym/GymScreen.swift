import SwiftUI

enum ServerStatus {
    case on, noKey, off

    /// Nil means the server did not answer.
    init(_ health: Health?) {
        guard let health, health.ok else {
            self = .off
            return
        }
        self = health.sarvamKey ? .on : .noKey
    }

    var text: String {
        switch self {
        case .on: "Server on"
        case .noKey: "Server on, no Sarvam key"
        case .off: "Server off"
        }
    }

    var symbol: String {
        switch self {
        case .on: "checkmark.circle"
        case .noKey: "key.slash"
        case .off: "network.slash"
        }
    }
}

struct GymScreen: View {
    @State private var status: ServerStatus?

    var body: some View {
        NavigationStack {
            // A scroll view only so that pull to refresh works.
            ScrollView {
                ContentUnavailableView {
                    Label("No stations yet", systemImage: "dumbbell")
                } description: {
                    if let status {
                        Label(status.text, systemImage: status.symbol)
                            .accessibilityIdentifier("server-status")
                    }
                }
                .containerRelativeFrame([.horizontal, .vertical])
            }
            .refreshable { await checkServer() }
            .task { await checkServer() }
            .navigationTitle("Gym")
        }
    }

    private func checkServer() async {
        let health = try? await ServerClient().health()
        // Leaving the tab cancels the request, which says nothing about the server.
        guard !Task.isCancelled else { return }
        status = ServerStatus(health)
    }
}
