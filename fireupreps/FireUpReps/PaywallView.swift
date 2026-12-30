import SwiftUI

/// The one honest paywall: the calculator and session timer stay free forever.
/// Pro adds custom lifts and session history, once, no subscription.
struct PaywallView: View {
    @ObservedObject var store: StoreManager
    var priceOverride: String? = nil
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                Image(systemName: "flame.fill")
                    .font(.system(size: 56))
                    .foregroundStyle(Color.brandAccent)
                    .padding(.top, 24)

                Text("Fire Up Reps Pro")
                    .font(.largeTitle.bold())

                Text("The warm-up calculator and rest timer are free forever. Go Pro for unlimited custom lifts and a full log of every warm-up session.")
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)

                VStack(alignment: .leading, spacing: 14) {
                    benefit("Unlimited custom lifts — rows, front squats, accessories")
                    benefit("Session history — every warm-up logged on-device")
                    benefit("Yours forever — no subscription, ever")
                    benefit("No account — works offline in any gym")
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal)

                Spacer()

                if store.unlocked {
                    Label("Pro unlocked — thank you!", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                        .font(.headline)
                } else {
                    Button {
                        Task { await store.purchase() }
                    } label: {
                        Text(priceOverride.map { "Unlock Pro — \($0) once" }
                             ?? store.product.map { "Unlock — \($0.displayPrice) once" }
                             ?? "Unlock Pro")
                            .fontWeight(.semibold)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.brandAccent)

                    Button("Restore purchase") {
                        Task { await store.restore() }
                    }
                    .font(.footnote)
                }

                if let error = store.purchaseError {
                    Text(error)
                        .font(.footnote)
                        .foregroundStyle(.red)
                }

                Text("No account. No cloud. Your workout data never leaves your phone.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.bottom, 16)
            }
            .padding()
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Not now") { dismiss() }
                }
            }
        }
    }

    private func benefit(_ text: String) -> some View {
        Label(text, systemImage: "checkmark")
            .font(.subheadline)
    }
}
