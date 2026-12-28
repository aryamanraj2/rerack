import SwiftUI

/// `-direction machine` or `-direction dust`, with `-state` for the moment to show and `-still YES` to stop the clock.
enum DirectionScreen {
    enum Moment: String {
        case live, bench, half, rerouted, demo, warmup, drop, heap0, heap3000, heap8190
    }

    static let moment = Moment(rawValue: UserDefaults.standard.string(forKey: "state") ?? "") ?? .live
    private static let isStill = UserDefaults.standard.bool(forKey: "still")
    private static let launched = Date()

    private static let opened = moment == .heap8190 ? Sample.at(19, 42) : Sample.now

    /// The sample's evening. It starts at two past seven, or at the end, and runs at normal speed.
    static var now: Date { isStill ? opened : opened + Date().timeIntervalSince(launched) }

    static func workout() -> Workout {
        switch moment {
        case .live, .demo, .heap3000: return Workout()
        case .bench: return Workout(session: Sample.benching())
        case .heap8190: return Workout(session: Sample.finished(), stations: [:], at: opened)
        case .heap0: return Workout(session: Sample.untouched())
        case .half:
            var workout = Workout()
            workout.setRest(elapsed: 75, at: Sample.now)
            return workout
        case .rerouted:
            var workout = Workout()
            workout.reroute(at: Sample.now)
            return workout
        case .warmup, .drop:
            var workout = Workout()
            workout.nextKind()
            if moment == .drop { workout.nextKind() }
            return workout
        }
    }

    @ViewBuilder static var chosen: some View {
        switch UserDefaults.standard.string(forKey: "direction") {
        case "machine": MachineScreen()
        case "dust": DustScreen()
        default: EmptyView()
        }
    }

    static var isChosen: Bool { ["machine", "dust"].contains(UserDefaults.standard.string(forKey: "direction")) }
}

/// Runs something when a movement of known length is over. The completion of `withAnimation` can come at once.
func after(_ seconds: Double, _ action: @escaping @MainActor () -> Void) {
    Task { @MainActor in
        do { try await Task.sleep(for: .seconds(seconds)) } catch { return }
        action()
    }
}

/// Both directions are drawn on a page of 402 by 874 points. On another phone the whole page is larger or smaller.
struct Page<Content: View>: View {
    var paper: Color
    @ViewBuilder var content: Content

    var body: some View {
        GeometryReader { space in
            content
                .frame(width: 402, height: 874, alignment: .topLeading)
                .scaleEffect(min(space.size.width / 402, space.size.height / 874), anchor: .top)
                // From the top, so the keyboard comes over it and does not push it.
                .frame(width: space.size.width, height: space.size.height, alignment: .top)
        }
        .background(paper)
        .ignoresSafeArea()
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
    }
}
