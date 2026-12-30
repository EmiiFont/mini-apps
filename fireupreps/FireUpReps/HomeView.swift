import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var gym: GymState
    @EnvironmentObject private var store: StoreManager

    @State private var exercise = Exercise.all[0]
    @State private var workingWeight: Double = 135
    @State private var showSession = false
    @State private var showPaywall = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Lift") {
                    Picker("Exercise", selection: exerciseID) {
                        ForEach(Exercise.all) { ex in
                            Text("\(ex.emoji) \(ex.name)").tag(ex.id)
                        }
                    }
                    HStack {
                        Text("Working weight")
                        Spacer()
                        Text("\(workingWeight, specifier: weightFormat) \(gym.unit.label)")
                            .fontWeight(.semibold)
                            .foregroundStyle(Color.accentColor)
                    }
                    Slider(value: $workingWeight, in: sliderRange, step: WarmupMath.smallestIncrement(for: gym.unit))
                        .onChange(of: workingWeight) { _, _ in gym.setLastWeight(workingWeight, for: exercise) }

                    Picker("Scheme", selection: schemeID) {
                        ForEach(WarmupScheme.all) { scheme in
                            Text(scheme.name).tag(scheme.id)
                        }
                    }
                }

                Section("Warm-up ladder") {
                    ladderRows
                }

                Section {
                    Button {
                        showSession = true
                    } label: {
                        Label("Fire it up", systemImage: "flame.fill")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                    }
                } footer: {
                    Text("Rest between warm-up sets: \(gym.restSeconds)s — change it in Settings.")
                }

                unitSection
            }
            .navigationTitle("Fire Up Reps")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink {
                        SettingsView()
                    } label: {
                        Image(systemName: "gearshape")
                    }
                }
                if !store.unlocked {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Pro") { showPaywall = true }
                            .font(.subheadline)
                    }
                }
            }
            .sheet(isPresented: $showSession) {
                SessionView(exercise: exercise, workingWeight: workingWeight)
            }
            .sheet(isPresented: $showPaywall) {
                PaywallView(store: store)
            }
        }
    }

    // MARK: Ladder

    private var ladder: [WarmupSet] {
        WarmupMath.warmupLadder(
            workingWeight: workingWeight,
            scheme: WarmupScheme.by(id: gym.schemeID),
            unit: gym.unit
        )
    }

    @ViewBuilder
    private var ladderRows: some View {
        let load = WarmupMath.plateLoad(for: workingWeight, bar: WarmupMath.barWeight(for: gym.unit), unit: gym.unit)
        HStack {
            Text("Working set")
                .font(.subheadline.weight(.semibold))
            Spacer()
            Text("\(workingWeight, specifier: weightFormat) \(gym.unit.label)")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.accentColor)
        }
        Text("Per side: \(load.display)")
            .font(.caption)
            .foregroundStyle(.secondary)

        ForEach(ladder) { set in
            HStack {
                Text("\(set.reps)×")
                    .font(.subheadline.monospacedDigit().weight(.semibold))
                    .frame(width: 34, alignment: .leading)
                Text(set.isBar ? "Bar" : "\(set.weight, specifier: weightFormat) \(gym.unit.label)")
                    .font(.subheadline)
                Spacer()
                let side = WarmupMath.plateLoad(for: set.weight, bar: WarmupMath.barWeight(for: gym.unit), unit: gym.unit)
                Text(side.display)
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
            }
        }
        if ladder.isEmpty {
            Text("Working weight is at or below the empty bar — no warm-up needed.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var unitSection: some View {
        Section("Units") {
            Picker("Units", selection: gymUnit) {
                ForEach(Unit.allCases) { u in Text(u.label).tag(u) }
            }
            .pickerStyle(.segmented)
            .listRowBackground(Color.clear)
        }
    }

    // MARK: Bindings & helpers

    private var exerciseID: Binding<String> {
        Binding(
            get: { exercise.id },
            set: { newID in
                exercise = Exercise.by(id: newID)
                workingWeight = gym.lastWeight(for: exercise)
            }
        )
    }

    private var schemeID: Binding<String> {
        Binding(
            get: { gym.schemeID },
            set: { gym.schemeID = $0 }
        )
    }

    private var gymUnit: Binding<Unit> {
        Binding(
            get: { gym.unit },
            set: { newUnit in
                let converted = WarmupMath.convert(workingWeight, from: gym.unit, to: newUnit)
                gym.unit = newUnit
                workingWeight = converted
            }
        )
    }

    private var sliderRange: ClosedRange<Double> {
        let bar = WarmupMath.barWeight(for: gym.unit)
        let max = bar + WarmupMath.smallestIncrement(for: gym.unit) * 100 // up to ~545 lbs / 270 kg
        return bar...max
    }

    private var weightFormat: String {
        gym.unit == .kgs && workingWeight.truncatingRemainder(dividingBy: 2.5) != 0 ? "%.2f" : "%.0f"
    }
}

extension WarmupMath {
    static func convert(_ weight: Double, from: Unit, to: Unit) -> Double {
        guard from != to else { return weight }
        let kg = from == .lbs ? weight * 0.453592 : weight
        return to == .lbs ? kg / 0.453592 : kg
    }
}
