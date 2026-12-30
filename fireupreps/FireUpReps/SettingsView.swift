import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var gym: GymState

    var body: some View {
        Form {
            Section("Rest between warm-up sets") {
                Picker("Rest", selection: $gym.restSeconds) {
                    Text("30 s").tag(30)
                    Text("60 s").tag(60)
                    Text("90 s").tag(90)
                    Text("120 s").tag(120)
                    Text("180 s").tag(180)
                }
                .pickerStyle(.segmented)
            }
            Section {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Fire Up Reps")
                        .font(.headline)
                    Text("Warm-up ladders and plate math for barbell lifters. On-device only — no account, no uploads, no analytics.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle("Settings")
    }
}
