import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var gym: GymState
    @EnvironmentObject private var store: StoreManager
    @EnvironmentObject private var pro: ProData

    @State private var showPaywall = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Units") {
                    Picker("Weight units", selection: unitBinding) {
                        Text("Pounds (lbs)").tag(Unit.lbs)
                        Text("Kilograms (kg)").tag(Unit.kgs)
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.brandSurface)

                    Text("Switching units converts your remembered working weights automatically.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .listRowBackground(Color.brandSurface)
                }

                Section("Rest between warm-up sets") {
                    Picker("Rest", selection: $gym.restSeconds) {
                        Text("30s").tag(30)
                        Text("60s").tag(60)
                        Text("90s").tag(90)
                        Text("2m").tag(120)
                        Text("3m").tag(180)
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.brandSurface)
                }

                Section {
                    if store.unlocked {
                        NavigationLink {
                            CustomLiftsView(pro: pro)
                        } label: {
                            Label("Custom lifts (\(pro.customExercises.count))", systemImage: "plus.circle")
                        }
                        .listRowBackground(Color.brandSurface)

                        NavigationLink {
                            HistoryView(pro: pro)
                        } label: {
                            Label("Session history (\(pro.history.count))", systemImage: "clock")
                        }
                        .listRowBackground(Color.brandSurface)
                    } else {
                        Button {
                            showPaywall = true
                        } label: {
                            HStack {
                                Image(systemName: "flame.fill")
                                    .foregroundStyle(Color.brandAccent)
                                Text("Upgrade to Pro" + priceSuffix)
                                    .foregroundStyle(.white)
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .listRowBackground(Color.brandSurface)
                    }
                } footer: {
                    Text("The calculator and session timer are free forever. Pro adds custom lifts and session history.")
                }

                Section("About") {
                    Text("On-device only — no account, no uploads, no analytics. Your weights never leave your phone.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .listRowBackground(Color.brandSurface)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.black)
            .navigationTitle("Settings")
            .sheet(isPresented: $showPaywall) {
                PaywallView(store: store)
            }
        }
    }

    private var priceSuffix: String {
        store.product.map { " — \($0.displayPrice)" } ?? ""
    }

    private var unitBinding: Binding<Unit> {
        Binding(
            get: { gym.unit },
            set: { newUnit in
                guard newUnit != gym.unit else { return }
                // Convert remembered weights so the slider lands where you left it.
                var updated: [String: Double] = [:]
                for (id, w) in gym.lastWeights {
                    updated[id] = WarmupMath.convert(w, from: gym.unit, to: newUnit)
                }
                gym.lastWeights = updated
                gym.unit = newUnit
            }
        )
    }
}
