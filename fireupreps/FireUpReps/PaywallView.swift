import SwiftUI

/// The one honest paywall: everything works free; the unlock removes the
/// watermark and raises export resolution. One-time purchase, no subscription.
struct PaywallView: View {
    @ObservedObject var store: StoreManager
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                Image(systemName: "checkmark.seal.fill")
                    .font(.system(size: 56))
                    .foregroundStyle(Color.accentColor)

                Text("One-time unlock")
                    .font(.largeTitle.bold())

                Text("Everything scans and exports free — your PDF just carries a watermark. The unlock removes it and sharpens exports for print.")
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)

                VStack(alignment: .leading, spacing: 14) {
                    benefit("No watermark on PDF exports")
                    benefit("Unlimited passport-photo exports")
                    benefit("High-resolution export for print")
                    benefit("Yours forever — no subscription, ever")
                    benefit("Works on all your devices")
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal)

                Spacer()

                if store.unlocked {
                    Label("Unlocked — thank you!", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                        .font(.headline)
                } else {
                    Button {
                        Task { await store.purchase() }
                    } label: {
                        Text(store.product.map { "Unlock — \($0.displayPrice) once" } ?? "Unlock")
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                    }
                    .buttonStyle(.borderedProminent)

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

                Text("No account. No uploads. This app never sends your ID anywhere.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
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
