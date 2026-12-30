import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var gym: GymState
    @EnvironmentObject private var store: StoreManager
    @EnvironmentObject private var pro: ProData

    @State private var exerciseID = "squat"
    @State private var workingWeight: Double = 135
    @State private var hydrated = false
    @State private var showSession = false
    @State private var showPaywall = false

    private var exercise: Exercise {
        Exercise.all.first { $0.id == exerciseID } ?? pro.customExercises.first { $0.id == exerciseID } ?? Exercise.all[0]
    }

    private var exercises: [Exercise] {
        Exercise.all + (store.unlocked ? pro.customExercises : [])
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    programChips

                    weightCard

                    ladderCard

                    Spacer(minLength: 12)
                }
                .padding(.horizontal)
                .padding(.top, 8)
                .padding(.bottom, 40)
            }
            .background(Color.black)
            .navigationTitle("Fire Up Reps")
            .onAppear {
                if !hydrated {
                    hydrated = true
                    workingWeight = gym.lastWeight(for: exercise)
                    let args = ProcessInfo.processInfo.arguments
                    if args.contains("--demo-heavy") {
                        gym.schemeID = "startingStrength"
                        workingWeight = 225
                    }
                    if args.contains("--show-session") { showSession = true }
                    if args.contains("--show-paywall") { showPaywall = true }
                }
            }
            .toolbar {
                if !store.unlocked {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Pro") { showPaywall = true }
                            .font(.subheadline.weight(.semibold))
                    }
                }
            }
            .safeAreaInset(edge: .bottom) {
                fireCTA
            }
            .fullScreenCover(isPresented: $showSession) {
                SessionView(exercise: exercise, workingWeight: workingWeight)
                    .environmentObject(store)
                    .environmentObject(pro)
            }
            .sheet(isPresented: $showPaywall) {
                PaywallView(
                    store: store,
                    priceOverride: ProcessInfo.processInfo.arguments.contains("--show-paywall") ? "$1.99" : nil
                )
            }
        }
    }

    // MARK: Program selector pills

    private var programChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(exercises) { ex in
                    Button {
                        exerciseID = ex.id
                        workingWeight = gym.lastWeight(for: ex)
                    } label: {
                        Text(ex.name)
                            .font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 9)
                            .foregroundStyle(exerciseID == ex.id ? .black : .white)
                            .background(
                                Capsule().fill(exerciseID == ex.id ? Color.brandAccent : Color.brandElevated)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.horizontal, -16)
        .padding(.leading, 16)
    }

    // MARK: Working weight hero card

    private var weightCard: some View {
        VStack(spacing: 16) {
            Text("WORKING WEIGHT")
                .font(.caption.weight(.bold))
                .foregroundStyle(.secondary)

            Text(String(format: "%.0f", workingWeight))
                .font(.system(size: 76, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.white)

            Text(gym.unit.label)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.brandAccent)

            // Quick increment buttons + slider
            HStack(spacing: 12) {
                stepButton(-inc)
                Slider(value: $workingWeight, in: sliderRange, step: inc)
                    .tint(.brandAccent)
                    .onChange(of: workingWeight) { _, _ in
                        gym.setLastWeight(workingWeight, for: exercise)
                    }
                stepButton(inc)
            }

            HStack(spacing: 8) {
                chip("Bar · \(barText)", value: bar)
                chip("60%", value: (workingWeight * 0.6).rounded(to: inc))
                chip("80%", value: (workingWeight * 0.8).rounded(to: inc))
            }

            Divider().background(Color.white.opacity(0.08))

            Menu {
                ForEach(WarmupScheme.all) { scheme in
                    Button {
                        gym.schemeID = scheme.id
                    } label: {
                        if gym.schemeID == scheme.id {
                            Label(scheme.name, systemImage: "checkmark")
                        } else {
                            Text(scheme.name)
                        }
                    }
                }
            } label: {
                HStack {
                    Image(systemName: "list.number")
                    Text(schemeLabel)
                        .font(.subheadline.weight(.semibold))
                    Image(systemName: "chevron.down")
                        .font(.caption2)
                }
                .foregroundStyle(.secondary)
            }
        }
        .padding(20)
        .background(Color.brandSurface, in: RoundedRectangle(cornerRadius: 24))
    }

    private var bar: Double { WarmupMath.barWeight(for: gym.unit) }
    private var inc: Double { WarmupMath.smallestIncrement(for: gym.unit) }

    private var barText: String {
        String(format: "%.0f", bar)
    }

    private var schemeLabel: String {
        WarmupScheme.by(id: gym.schemeID).name
    }

    private var sliderRange: ClosedRange<Double> {
        bar...(bar + inc * 100)
    }

    private func stepButton(_ delta: Double) -> some View {
        Button {
            let next = workingWeight + delta
            guard next >= bar, next <= bar + inc * 100 else { return }
            workingWeight = next
            gym.setLastWeight(workingWeight, for: exercise)
        } label: {
            Text(delta > 0 ? "+" : "−")
                .font(.title3.weight(.bold))
                .frame(width: 38, height: 38)
                .background(Color.brandElevated, in: Circle())
                .foregroundStyle(.white)
        }
        .buttonStyle(.plain)
    }

    private func chip(_ label: String, value: Double) -> some View {
        Button {
            workingWeight = max(bar, value)
            gym.setLastWeight(workingWeight, for: exercise)
        } label: {
            Text(label)
                .font(.caption.weight(.medium))
                .foregroundStyle(.white.opacity(0.75))
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Color.brandElevated, in: Capsule())
        }
        .buttonStyle(.plain)
    }

    // MARK: Ladder card

    private var ladder: [WarmupSet] {
        WarmupMath.warmupLadder(
            workingWeight: workingWeight,
            scheme: WarmupScheme.by(id: gym.schemeID),
            unit: gym.unit
        )
    }

    private var ladderCard: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Warm-up ladder")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Text("\(ladder.count) sets")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
            .padding(.bottom, 12)

            ForEach(Array(ladder.enumerated()), id: \.element.id) { idx, set in
                HStack(spacing: 14) {
                    Text("\(idx + 1)")
                        .font(.caption.weight(.bold))
                        .frame(width: 26, height: 26)
                        .background(Color.brandElevated, in: Circle())
                        .foregroundStyle(.secondary)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(set.isBar ? "Empty bar" : String(format: "%.0f %@", set.weight, gym.unit.label))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white)
                        Text("× \(set.reps) reps")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    let side = WarmupMath.plateLoad(for: set.weight, bar: bar, unit: gym.unit)
                    Text(side.display)
                        .font(.caption.monospaced())
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 10)
                if idx < ladder.count - 1 {
                    Divider().background(Color.white.opacity(0.06))
                }
            }

            // Working set footer row
            Divider().background(Color.brandAccent.opacity(0.4)).padding(.vertical, 6)
            HStack {
                Text("🎯")
                Text("Working set").font(.subheadline.weight(.bold)).foregroundStyle(.white)
                Spacer()
                let side = WarmupMath.plateLoad(for: workingWeight, bar: bar, unit: gym.unit)
                Text(String(format: "%.0f %@ · %@ per side", workingWeight, gym.unit.label, side.display))
                    .font(.caption.monospaced().weight(.semibold))
                    .foregroundStyle(Color.brandAccent)
            }
            .padding(.top, 4)
        }
        .padding(20)
        .background(Color.brandSurface, in: RoundedRectangle(cornerRadius: 24))
    }

    // MARK: Floating CTA

    private var fireCTA: some View {
        Button {
            showSession = true
        } label: {
            HStack {
                Image(systemName: "flame.fill")
                Text("Fire it up")
                    .fontWeight(.bold)
            }
            .font(.headline)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(Color.brandAccent, in: Capsule())
            .foregroundStyle(.black)
        }
        .buttonStyle(.plain)
        .padding(.horizontal)
        .padding(.bottom, 8)
        .background(.black.opacity(0.85))
    }
}

extension Double {
    func rounded(to increment: Double) -> Double {
        (self / increment).rounded() * increment
    }
}
