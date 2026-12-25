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

    // M1-C adds: init(state:me:now:) and marking(_:_:now:config:)
}
