import SwiftUI
import UIKit

/// The fire-it-up session: walks the warm-up ladder set by set with a rest
/// timer and haptic cues between sets, ending at the working weight.
struct SessionView: View {
    let exercise: Exercise
    let workingWeight: Double

    @EnvironmentObject private var gym: GymState
    @EnvironmentObject private var store: StoreManager
    @EnvironmentObject private var pro: ProData
    @Environment(\.dismiss) private var dismiss

    @State private var index = 0
    @State private var resting = false
    @State private var secondsLeft = 0
    @State private var timer: Timer?

    @State private var ladder: [WarmupSet]
    @State private var bar: Double

    init(exercise: Exercise, workingWeight: Double) {
        self.exercise = exercise
        self.workingWeight = workingWeight
        let scheme = WarmupScheme.by(id: GymState.shared.schemeID)
        _ladder = State(initialValue: WarmupMath.warmupLadder(workingWeight: workingWeight, scheme: scheme, unit: GymState.shared.unit))
        _bar = State(initialValue: WarmupMath.barWeight(for: GymState.shared.unit))
    }

    private var isFinal: Bool { index >= ladder.count }

    var body: some View {
        NavigationStack {
            VStack(spacing: 28) {
                Label(exercise.name, systemImage: "flame.fill")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(Color.brandAccent)
                    .padding(.top, 24)

                currentSetCard

                Spacer()

                if resting {
                    restRing
                } else {
                    Button {
                        advance()
                    } label: {
                        Label(
                            isFinal ? "Done — go lift" : (index == 0 ? "First set done" : "Set done — rest"),
                            systemImage: isFinal ? "checkmark.circle.fill" : "flame.fill"
                        )
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(isFinal ? .green : .brandAccent)
                }

                Button("End session") { dismiss() }
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(.bottom, 16)
            }
            .padding(.horizontal)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
            .onDisappear { timer?.invalidate() }
        }
    }

    // MARK: Current set

    private var currentSetCard: some View {
        VStack(spacing: 10) {
            if isFinal {
                Image(systemName: "flame.fill")
                    .font(.system(size: 44))
                    .foregroundStyle(.orange)
                Text("Working set")
                    .font(.title2.weight(.bold))
                Text(workLabelText())
                    .font(.title3)
                    .foregroundStyle(.secondary)
                let load = WarmupMath.plateLoad(for: workingWeight, bar: bar, unit: gym.unit)
                Text("Per side: \(load.display)")
                    .font(.subheadline.monospaced())
                    .foregroundStyle(.secondary)
            } else {
                let set = ladder[index]
                Text("Warm-up \(index + 1) of \(ladder.count)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .textCase(.uppercase)
                Text(setDisplay(set))
                    .font(.system(size: 44, weight: .bold, design: .rounded))
                    .monospacedDigit()
                let load = WarmupMath.plateLoad(for: set.weight, bar: bar, unit: gym.unit)
                Text("Per side: \(load.display)")
                    .font(.subheadline.monospaced())
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 40)
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity)
        .background(Color.brandSurface, in: RoundedRectangle(cornerRadius: 20))
        .padding(.horizontal)
    }

    private var restRing: some View {
        VStack(spacing: 12) {
            ZStack {
                Circle()
                    .stroke(.quaternary, lineWidth: 10)
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(Color.brandAccent, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.linear(duration: 1), value: secondsLeft)
                Text("\(secondsLeft)s")
                    .font(.system(size: 40, weight: .bold, design: .rounded))
                    .monospacedDigit()
            }
            .frame(width: 160, height: 160)
            Text("Rest — next: \(nextLabel)")
                .foregroundStyle(.secondary)
        }
    }

    private var progress: CGFloat {
        let total = Double(gym.restSeconds)
        return total > 0 ? CGFloat(total - Double(secondsLeft)) / CGFloat(total) : 0
    }

    private var nextLabel: String {
        let nextIndex = index + 1
        if nextIndex >= ladder.count {
            return String(format: "working set %.0f %@", workingWeight, gym.unit.label)
        }
        let s = ladder[nextIndex]
        return String(format: "%dx %.0f %@", s.reps, s.weight, gym.unit.label)
    }

    private func workLabelText() -> String {
        String(format: "%.0f %@ — go!", workingWeight, gym.unit.label)
    }

    private func setDisplay(_ set: WarmupSet) -> String {
        set.isBar ? "Bar" : String(format: "%d× %.0f %@", set.reps, set.weight, gym.unit.label)
    }

    // MARK: Flow

    private func advance() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        if isFinal {
            if store.unlocked {
                pro.logSession(
                    exercise: exercise.name,
                    weight: workingWeight,
                    unit: gym.unit,
                    scheme: WarmupScheme.by(id: gym.schemeID).name,
                    sets: ladder.count
                )
            }
            dismiss()
            return
        }
        index += 1
        if index >= ladder.count {
            timer?.invalidate()
            resting = false
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            return
        }
        startRest()
    }

    private func startRest() {
        resting = true
        secondsLeft = gym.restSeconds
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { t in
            secondsLeft -= 1
            if secondsLeft <= 3 && secondsLeft > 0 {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
            }
            if secondsLeft <= 0 {
                t.invalidate()
                resting = false
                UINotificationFeedbackGenerator().notificationOccurred(.success)
            }
        }
    }
}
