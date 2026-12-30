import Foundation

/// A warm-up scheme: the sequence of (fraction of working weight, reps).
/// `isBar` entries load the empty bar.
struct WarmupScheme: Identifiable {
    let id: String
    let name: String
    let sets: [(fraction: Double, reps: Int, isBar: Bool)]

    static let all: [WarmupScheme] = [
        WarmupScheme(
            id: "startingStrength",
            name: "Starting Strength",
            sets: [(0, 5, true), (0, 5, true), (0.55, 5, false), (0.70, 3, false), (0.85, 2, false)]
        ),
        WarmupScheme(
            id: "strongLifts",
            name: "StrongLifts 5×5",
            sets: [(0, 5, true), (0.50, 5, false), (0.75, 3, false)]
        ),
        WarmupScheme(
            id: "greyskull",
            name: "Greyskull LP",
            sets: [(0, 5, true), (0.55, 5, false), (0.70, 3, false), (0.85, 1, false)]
        ),
        WarmupScheme(
            id: "fsl",
            name: "5/3/1 (training max)",
            sets: [(0.40, 5, false), (0.50, 5, false), (0.60, 3, false)]
        ),
        WarmupScheme(
            id: "maxSingle",
            name: "Max single",
            sets: [(0.30, 5, false), (0.50, 3, false), (0.65, 2, false), (0.80, 1, false), (0.90, 1, false), (0.95, 1, false)]
        ),
    ]

    static func by(id: String) -> WarmupScheme {
        all.first { $0.id == id } ?? all[0]
    }
}

/// The barbell lifts shipped with the app.
struct Exercise: Identifiable, Codable, Equatable {
    let id: String
    let name: String
    let emoji: String

    static let all: [Exercise] = [
        Exercise(id: "squat", name: "Squat", emoji: "🦵"),
        Exercise(id: "bench", name: "Bench Press", emoji: "💪"),
        Exercise(id: "press", name: "Overhead Press", emoji: "🏋️"),
        Exercise(id: "deadlift", name: "Deadlift", emoji: "🔥"),
        Exercise(id: "clean", name: "Power Clean", emoji: "⚡️"),
    ]

    static func by(id: String) -> Exercise {
        all.first { $0.id == id } ?? all[0]
    }
}
