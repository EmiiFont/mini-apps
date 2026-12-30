import SwiftUI

/// Pro: custom lift manager.
struct CustomLiftsView: View {
    @ObservedObject var pro: ProData
    @State private var newName = ""

    var body: some View {
        Form {
            Section("Add a lift") {
                HStack {
                    TextField("e.g., Front Squat, Barbell Row", text: $newName)
                    Button("Add") {
                        pro.addExercise(name: newName)
                        newName = ""
                    }
                    .buttonStyle(.borderless)
                    .disabled(newName.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            Section("Your custom lifts") {
                ForEach(pro.customExercises) { ex in
                    Text(ex.name)
                }
                .onDelete(perform: pro.removeExercises)
                if pro.customExercises.isEmpty {
                    Text("Custom lifts appear in the exercise picker.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color.black)
        .navigationTitle("Custom lifts")
    }
}

/// Pro: local history of warm-up sessions logged via "Fire it up".
struct HistoryView: View {
    @ObservedObject var pro: ProData

    var body: some View {
        Group {
            if pro.history.isEmpty {
                ContentUnavailableView(
                    "No sessions yet",
                    systemImage: "clock",
                    description: Text("Complete a warm-up session with \"Fire it up\" to log it here.")
                )
            } else {
                List(pro.history) { rec in
                    VStack(alignment: .leading, spacing: 3) {
                        HStack {
                            Text(rec.exerciseName).font(.subheadline.weight(.semibold))
                            Spacer()
                            Text(String(format: "%.0f %@", rec.workingWeight, rec.unit.label))
                                .font(.subheadline.monospacedDigit())
                                .foregroundStyle(Color.brandAccent)
                        }
                        Text("\(rec.schemeName) · \(rec.setsCompleted) warm-up sets · \(rec.date.formatted(date: .abbreviated, time: .shortened))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .listRowBackground(Color.brandSurface)
                }
                .scrollContentBackground(.hidden)
            }
        }
        .background(Color.black)
        .navigationTitle("History")
    }
}
