import Foundation
import Combine

/// Pro: custom lifts saved by the user and a local log of completed warm-up
/// sessions. Everything stays on-device (Application Support JSON).
final class ProData: ObservableObject {
    @Published var customExercises: [Exercise] {
        didSet { save() }
    }
    @Published var history: [SessionRecord] {
        didSet { save() }
    }

    private let file: URL

    struct SessionRecord: Codable, Identifiable {
        let id: UUID
        let date: Date
        let exerciseName: String
        let workingWeight: Double
        let unit: Unit
        let schemeName: String
        let setsCompleted: Int
    }

    init() {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("FireUpReps", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        file = dir.appendingPathComponent("pro.json")
        if let data = try? Data(contentsOf: file),
           let decoded = try? JSONDecoder().decode(Store.self, from: data) {
            customExercises = decoded.customExercises
            history = decoded.history
        } else {
            customExercises = []
            history = []
        }
    }

    private struct Store: Codable {
        var customExercises: [Exercise]
        var history: [SessionRecord]
    }

    private func save() {
        let store = Store(customExercises: customExercises, history: history)
        if let data = try? JSONEncoder().encode(store) {
            try? data.write(to: file)
        }
    }

    func addExercise(name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let ex = Exercise(id: "custom-\(UUID().uuidString.prefix(8))", name: trimmed, emoji: "🏋️")
        customExercises.append(ex)
    }

    func removeExercises(offsets: IndexSet) {
        customExercises.remove(atOffsets: offsets)
    }

    func logSession(exercise: String, weight: Double, unit: Unit, scheme: String, sets: Int) {
        history.insert(SessionRecord(
            id: UUID(), date: Date(), exerciseName: exercise,
            workingWeight: weight, unit: unit, schemeName: scheme, setsCompleted: sets
        ), at: 0)
        if history.count > 200 { history.removeLast(history.count - 200) }
    }
}
