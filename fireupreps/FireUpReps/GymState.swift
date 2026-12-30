import Foundation
import Combine

/// All user-adjustable state, persisted locally so the app remembers last
/// session's weights, unit, scheme, and rest length. Never leaves the phone.
final class GymState: ObservableObject {
    static let shared = GymState()

    @Published var unit: Unit {
        didSet { save() }
    }
    @Published var schemeID: String {
        didSet { save() }
    }
    @Published var restSeconds: Int {
        didSet { save() }
    }
    /// Last working weight per exercise id.
    @Published var lastWeights: [String: Double] {
        didSet { save() }
    }

    private let file: URL

    init() {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("FireUpReps", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        file = dir.appendingPathComponent("state.json")

        if let data = try? Data(contentsOf: file),
           let decoded = try? JSONDecoder().decode(StateFile.self, from: data) {
            unit = decoded.unit
            schemeID = decoded.schemeID
            restSeconds = decoded.restSeconds
            lastWeights = decoded.lastWeights
        } else {
            let isUS = Locale.current.measurementSystem == .us || Locale.current.regionCode == "US"
            unit = isUS ? .lbs : .kgs
            schemeID = WarmupScheme.all[0].id
            restSeconds = 90
            lastWeights = [:]
        }
    }

    private struct StateFile: Codable {
        var unit: Unit
        var schemeID: String
        var restSeconds: Int
        var lastWeights: [String: Double]
    }

    private func save() {
        let state = StateFile(unit: unit, schemeID: schemeID, restSeconds: restSeconds, lastWeights: lastWeights)
        if let data = try? JSONEncoder().encode(state) {
            try? data.write(to: file)
        }
    }

    func lastWeight(for exercise: Exercise) -> Double {
        lastWeights[exercise.id] ?? WarmupMath.barWeight(for: unit) * 3 // 135 lbs / 60 kg default
    }

    func setLastWeight(_ weight: Double, for exercise: Exercise) {
        lastWeights[exercise.id] = weight
    }
}
