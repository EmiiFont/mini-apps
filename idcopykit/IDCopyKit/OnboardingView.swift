import SwiftUI

/// First-launch card that sets expectations before the first scan —
/// kills the "paywall ambush" surprise the whole category is hated for.
struct OnboardingView: View {
    var onDone: () -> Void

    var body: some View {
        VStack(spacing: 28) {
            Spacer()

            Image(systemName: "checkmark.shield.fill")
                .font(.system(size: 64))
                .foregroundStyle(Color.accentColor)

            Text("Your ID never leaves your phone")
                .font(.largeTitle.bold())
                .multilineTextAlignment(.center)
                .padding(.horizontal)

            VStack(alignment: .leading, spacing: 18) {
                point("lock.shield", "Everything runs on-device. No account, no uploads, no analytics.")
                point("doc.badge.plus", "Scan, preview and export free — the PDF carries a watermark.")
                point("seal", "$3.99 once removes the watermark forever. No subscription, ever.")
            }
            .padding(.horizontal)

            Spacer()

            Button {
                onDone()
            } label: {
                Text("Get started")
                    .fontWeight(.semibold)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
            }
            .buttonStyle(.borderedProminent)
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
    }

    private func point(_ icon: String, _ text: String) -> some View {
        Label {
            Text(text).font(.subheadline)
        } icon: {
            Image(systemName: icon).foregroundStyle(Color.accentColor)
        }
    }
}
