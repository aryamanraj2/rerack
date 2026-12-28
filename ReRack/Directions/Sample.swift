import Foundation
import SessionCore

/// The one push day both directions show.
enum Sample {
    /// Two minutes past seven in the evening, 24 minutes in.
    static let now = at(19, 2)

    static func at(_ hour: Int, _ minute: Int, _ second: Int = 0) -> Date {
        let day = DateComponents(year: 2026, month: 12, day: 28, hour: hour, minute: minute, second: second)
        return Calendar.current.date(from: day) ?? .distantPast
    }

    static func session() -> Session {
        Session(name: "push", startedAt: at(18, 38), blocks: [
            block("bench-press", sets: 4, reps: 8, kg: 80, logged: [
                LoggedSet(kg: 80, reps: 8, at: at(18, 42)), LoggedSet(kg: 80, reps: 8, at: at(18, 46)),
                LoggedSet(kg: 80, reps: 7, at: at(18, 50)), LoggedSet(kg: 80, reps: 7, at: at(18, 54)),
            ]),
            block("incline-dumbbell-press", sets: 3, reps: 10, kg: 30,
                  logged: [LoggedSet(kg: 30, reps: 10, at: now.addingTimeInterval(-78))]),
            block("seated-dumbbell-press", sets: 3, reps: 10, kg: 22.5),
            block("cable-fly", sets: 3, reps: 12, kg: 15),
            block("dumbbell-lateral-raise", sets: 4, reps: 15, kg: 10),
            block("cable-pushdown", sets: 3, reps: 12, kg: 25),
        ])
    }

    /// The same day with every set done as planned, each when the plan said.
    static func finished() -> Session {
        var session = session()
        for (block, lift) in Workout(session: session).lifts.enumerated() {
            for index in lift.block.sets.indices where lift.block.sets[index].logged == nil {
                let set = lift.block.sets[index]
                session.blocks[block].sets[index].logged = LoggedSet(
                    kg: set.targetKg, reps: set.targetReps,
                    at: lift.endsAt - Double(lift.block.sets.count - 1 - index) * Workout.setSeconds(lift.block.exercise))
            }
        }
        return session
    }

    /// Bench half done, to show a barbell. This one starts nine minutes ago.
    static func benching() -> Session {
        var session = session()
        session.startedAt = at(18, 53)
        session.blocks[0].sets[0].logged?.at = at(18, 57)
        session.blocks[0].sets[1].logged?.at = at(19, 1)
        session.blocks[0].sets[2].logged = nil
        session.blocks[0].sets[3].logged = nil
        session.blocks[1].sets[0].logged = nil
        return session
    }

    /// Before the first set.
    static func untouched() -> Session {
        var session = session()
        for block in session.blocks.indices {
            for index in session.blocks[block].sets.indices { session.blocks[block].sets[index].logged = nil }
        }
        return session
    }

    /// What was lifted the last time, set by set.
    static let lastTime: [String: [(kg: Double, reps: Int)]] = [
        "bench-press": [(77.5, 8), (77.5, 8), (77.5, 7), (77.5, 7)],
        "incline-dumbbell-press": [(30, 10), (30, 9), (27.5, 10)],
        "seated-dumbbell-press": [(22.5, 10), (22.5, 9), (22.5, 8)],
        "cable-fly": [(15, 12), (15, 12), (15, 11)],
        "dumbbell-lateral-raise": [(10, 15), (10, 14), (10, 13), (10, 12)],
        "cable-pushdown": [(25, 12), (25, 11), (25, 10)],
    ]

    /// All three states at once. The fly and the pushdown stand at different cables.
    static let stations: [String: Availability] = [
        "cable-fly": .busy(until: at(19, 11)),
        "cable-pushdown": .gone,
    ]

    /// What a set has to reach to be a record, in kilos. The first bench set of the day got there.
    static let records = ["bench-press 0": 80.0]

    /// The fewest plates that make the weight, largest first.
    static func platesPerSide(kg: Double, bar: Double) -> [Double] {
        var side = (kg - bar) / 2
        var plates: [Double] = []
        for plate in Bundled.config.platesKg {
            while side >= plate {
                plates.append(plate)
                side -= plate
            }
        }
        return plates
    }

    private static func block(_ id: String, sets: Int, reps: Int, kg: Double, logged: [LoggedSet] = []) -> Block {
        guard let exercise = Bundled.exercises.first(where: { $0.id == id }) else {
            preconditionFailure("\(id) is not in exercises.json")
        }
        let rest = Bundled.config.rest
        return Block(exercise: exercise, sets: (0..<sets).map { index in
            SessionSet(targetReps: reps, targetKg: kg, logged: logged.indices.contains(index) ? logged[index] : nil)
        }, restSeconds: exercise.pattern.isCompound ? rest.compoundSeconds : rest.isolationSeconds)
    }
}

extension Exercise {
    /// Two dumbbells move twice the weight that is written on one.
    var hands: Double { load == .dumbbell ? 2 : 1 }

    func kilos(kg: Double, reps: Int) -> Int { Int((kg * Double(reps) * hands).rounded()) }
}

extension Session {
    var kilosMoved: Int {
        blocks.reduce(0) { total, block in
            total + block.sets.compactMap(\.logged).reduce(0) { $0 + block.exercise.kilos(kg: $1.kg ?? 0, reps: $1.reps) }
        }
    }
}
