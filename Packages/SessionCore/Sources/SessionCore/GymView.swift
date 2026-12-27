import Foundation

public enum Availability: Sendable, Hashable {
    case free
    case busy(until: Date)
    /// Broken, or the gym does not have it.
    case gone
}

/// Stations from one lifter's point of view. Holds only the stations the gym has.
public struct GymView: Sendable, Hashable {
    public var stations: [Station: Availability]

    public init(stations: [Station: Availability]) {
        self.stations = stations
    }

    /// The worst of its stations: gone, then the latest busy, then free.
    /// A station the gym lacks counts as free when `planned`, otherwise as gone.
    public func availability(of exercise: Exercise, planned: Bool) -> Availability {
        var worst = Availability.free
        for station in exercise.stations {
            switch (stations[station] ?? (planned ? .free : .gone), worst) {
            case (.gone, _): return .gone
            case (.busy(let a), .busy(let b)): worst = .busy(until: max(a, b))
            case (.busy(let a), _): worst = .busy(until: a)
            case (.free, _): break
            }
        }
        return worst
    }

    public init(state: GymState, me: String, now: Date, config: Config) {
        stations = [:]
        for s in state.stations {
            let sharing = state.workIns.contains { workIn in
                workIn.station == s.station && workIn.partners.contains { $0.memberId == me }
            }
            let mine = sharing || s.heldFor == me || s.users.contains { $0.memberId == me }
            let heldForOther = s.heldFor != nil && s.heldFor != me
            if s.broken {
                stations[s.station] = .gone
            } else if mine || s.free - (heldForOther ? 1 : 0) > 0 {
                stations[s.station] = .free
            } else {
                let freeAt = [s.freeAt, heldForOther ? s.heldUntil : nil].compactMap(\.self).max()
                    ?? now.adding(minutes: config.timing.occupiedMinutes)
                // A time that has passed means that person is running over.
                stations[s.station] = .busy(until: freeAt > now ? freeAt : now.adding(minutes: 1))
            }
        }
    }

    /// The same gym after I tap one of the three Taken buttons.
    public func marking(_ station: Station, _ reason: TakenReason, now: Date, config: Config) -> GymView {
        var live: Date?
        if case .busy(let until) = stations[station], until > now { live = until }
        var view = self
        view.stations[station] = switch reason {
        case .occupied: .busy(until: live ?? now.adding(minutes: config.timing.occupiedMinutes))
        case .queue: .busy(until: max(live ?? now, now.adding(minutes: config.timing.queueMinutes)))
        case .broken: .gone
        }
        return view
    }
}

extension Date {
    func adding(minutes: Double) -> Date { addingTimeInterval(minutes * 60) }
    /// Rounded far below a second, so ten minutes from now is exactly 10 and not a hair more.
    func minutes(since other: Date) -> Double { (timeIntervalSince(other) / 60 * 10_000).rounded() / 10_000 }
}
