import Foundation

/// One warm-up set: the weight to load and the reps to perform.
struct WarmupSet: Equatable, Identifiable {
    let weight: Double
    let reps: Int
    let isBar: Bool

    var id: String { "\(weight)-\(reps)-\(isBar)" }
}

/// Plate loading for one side of the bar.
struct PlateLoad: Equatable {
    let plates: [Double] // per side, heaviest first

    var display: String {
        plates.isEmpty ? "empty bar" : plates.map { formatted($0) }.joined(separator: " ")
    }

    private func formatted(_ v: Double) -> String {
        // Exact decimal without trailing .0 — 1.25 must never round to 1.2.
        v.truncatingRemainder(dividingBy: 1) == 0
            ? String(Int(v.rounded()))
            : String(format: "%g", v)
    }
}

// MARK: - Warm-up math

enum WarmupMath {
    /// Plate denominations, heaviest first (per side).
    static func plates(for unit: Unit) -> [Double] {
        switch unit {
        case .lbs: return [45, 35, 25, 10, 5, 2.5]
        case .kgs: return [25, 20, 15, 10, 5, 2.5, 1.25]
        }
    }

    /// Smallest total weight increment (a pair of the smallest plates).
    static func smallestIncrement(for unit: Unit) -> Double {
        switch unit {
        case .lbs: return 5 // 2.5 per side
        case .kgs: return 2.5
        }
    }

    static func barWeight(for unit: Unit) -> Double {
        switch unit {
        case .lbs: return 45
        case .kgs: return 20
        }
    }

    static func convert(_ weight: Double, from: Unit, to: Unit) -> Double {
        guard from != to else { return weight }
        let kg = from == .lbs ? weight * 0.453592 : weight
        let converted = to == .lbs ? kg / 0.453592 : kg
        return roundToPlates(converted, bar: barWeight(for: to), unit: to)
    }

    /// Rounds a target weight down to the nearest loadable increment.
    static func roundToPlates(_ weight: Double, bar: Double, unit: Unit) -> Double {
        let inc = smallestIncrement(for: unit)
        guard weight >= bar else { return bar }
        return bar + ((weight - bar) / inc).rounded(.down) * inc
    }

    /// The warm-up ladder for a working weight under a scheme.
    /// Weights are rounded to loadable increments and deduplicated in
    /// sequence (never repeat the same load twice in a row).
    static func warmupLadder(workingWeight: Double, scheme: WarmupScheme, unit: Unit) -> [WarmupSet] {
        let bar = barWeight(for: unit)
        let working = roundToPlates(workingWeight, bar: bar, unit: unit)
        guard working > bar else { return [] } // too light to warm up

        var ladder: [WarmupSet] = []
        for entry in scheme.sets {
            let raw = entry.isBar ? bar : working * entry.fraction
            let rounded = entry.isBar ? bar : max(roundToPlates(raw, bar: bar, unit: unit), bar)
            if let last = ladder.last, last.weight == rounded {
                continue // skip duplicate consecutive loads
            }
            ladder.append(WarmupSet(weight: rounded, reps: entry.reps, isBar: entry.isBar))
        }
        // Never end a warm-up at the working weight itself.
        while let last = ladder.last, last.weight >= working {
            ladder.removeLast()
        }
        return ladder
    }

    /// Plates per side for a given total weight.
    static func plateLoad(for weight: Double, bar: Double, unit: Unit) -> PlateLoad {
        var remainder = (weight - bar) / 2
        var loaded: [Double] = []
        for p in plates(for: unit) where remainder > 0 {
            while remainder >= p - 0.001 {
                loaded.append(p)
                remainder -= p
            }
        }
        return PlateLoad(plates: loaded) // already heaviest-first
    }
}

// MARK: - Units

enum Unit: String, CaseIterable, Identifiable, Codable {
    case lbs, kgs

    var id: String { rawValue }
    var label: String { rawValue.uppercased() }
}
