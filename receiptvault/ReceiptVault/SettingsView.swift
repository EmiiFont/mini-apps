import SwiftUI
import UserNotifications

struct SettingsView: View {
    @Environment(VaultStore.self) private var vault
    @Environment(StoreManager.self) private var store

    @State private var showPaywall = false
    @State private var testSent = false
    @State private var statusValue: Int = 0

    private var notificationsEnabled: Bool {
        statusValue == UNAuthorizationStatus.authorized.rawValue
            || statusValue == UNAuthorizationStatus.provisional.rawValue
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Deadline notifications") {
                    LabeledContent("Status") {
                        Text(notificationsEnabled ? "Enabled" : (statusValue == UNAuthorizationStatus.denied.rawValue ? "Blocked in iOS Settings" : "Not enabled"))
                            .foregroundStyle(notificationsEnabled ? .green : .secondary)
                    }
                    if notificationsEnabled {
                        Button("Send a test alert (10 seconds)") {
                            Task {
                                try? await NotificationManager.sendTestNotification()
                                testSent = true
                            }
                        }
                        if testSent {
                            Text("Test scheduled — lock your phone or switch apps in the next 10 seconds to see it.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    } else if statusValue == UNAuthorizationStatus.denied.rawValue {
                        Button("Open iOS Settings") {
                            if let url = URL(string: UIApplication.openSettingsURLString) {
                                UIApplication.shared.open(url)
                            }
                        }
                    } else {
                        Button("Enable notifications") {
                            Task { await vault.requestNotifications() }
                        }
                    }
                }

                Section("Pro unlock") {
                    LabeledContent("Free vault slots") {
                        Text(store.unlocked ? "Unlimited" : "\(vault.items.count) of \(VaultStore.freeItemLimit) used")
                    }
                    if store.unlocked {
                        Label("Pro unlocked — thank you!", systemImage: "checkmark.seal.fill")
                            .foregroundStyle(.green)
                    } else {
                        Button {
                            showPaywall = true
                        } label: {
                            Label("Unlock Pro — \(priceText)", systemImage: "lock.open")
                        }
                    }
                    Button("Restore purchase") {
                        Task { await store.restore() }
                    }
                }

                Section("Privacy & about") {
                    Label("On-device storage only", systemImage: "iphone")
                    Label("No accounts, no cloud servers", systemImage: "icloud.slash")
                    Label("Receipt photos never uploaded", systemImage: "photo.badge.checkmark")
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Receipt Vault")
                            .font(.subheadline.weight(.semibold))
                        Text("Track return windows and warranties. Export clean PDF claim packets. One-time Pro purchase — never a subscription.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                }
            }
            .navigationTitle("Settings")
            .task {
                statusValue = await NotificationManager.status().rawValue
            }
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.willEnterForegroundNotification)) { _ in
                Task { statusValue = await NotificationManager.status().rawValue }
            }
            .sheet(isPresented: $showPaywall) {
                PaywallView()
            }
        }
    }

    private var priceText: String {
        store.product?.displayPrice ?? "$4.99"
    }
}

struct PaywallView: View {
    @Environment(StoreManager.self) private var store
    @Environment(\.dismiss) private var dismiss

    var priceOverride: String? = nil

    private var buttonPrice: String {
        priceOverride ?? store.product?.displayPrice ?? "$4.99"
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    VStack(spacing: 12) {
                        Image(systemName: "checkmark.shield.fill")
                            .font(.system(size: 64))
                            .foregroundStyle(Color.accentColor)
                            .padding(.top, 24)
                        Text("Receipt Vault Pro")
                            .font(.title.bold())
                        Text("Keep every receipt and warranty protected — pay once, use it for life.")
                            .font(.body)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.horizontal)

                    VStack(alignment: .leading, spacing: 16) {
                        row("receipt.fill", "Unlimited receipts", "No 5-item cap — save every purchase and store warranty.")
                        row("doc.richtext", "Warranty claim PDF exports", "One clean PDF with item summary, deadline, and receipt photos — ready to email a store.")
                        row("banknote", "One-time price, no subscription", "Never a monthly fee. Works offline with zero accounts.")
                    }
                    .padding()
                    .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 20))
                    .padding(.horizontal)

                    VStack(spacing: 12) {
                        if store.unlocked {
                            Label("Pro unlocked — thank you!", systemImage: "checkmark.circle.fill")
                                .font(.headline)
                                .foregroundStyle(.green)
                                .padding(.vertical, 12)
                        } else {
                            Button {
                                Task { await store.purchase() }
                            } label: {
                                Text("Unlock for \(buttonPrice)")
                                    .font(.headline)
                                    .frame(maxWidth: .infinity)
                                    .frame(minHeight: 28)
                            }
                            .buttonStyle(.borderedProminent)
                            .controlSize(.large)
                            .padding(.horizontal)

                            Button("Restore purchase") {
                                Task { await store.restore() }
                            }
                            .font(.subheadline)
                        }

                        if let error = store.purchaseError {
                            Text(error)
                                .font(.footnote)
                                .foregroundStyle(.red)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal)
                        }
                    }
                }
            }
            .background(Color(.systemGroupedBackground))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Not now") { dismiss() }
                }
            }
        }
    }

    private func row(_ symbol: String, _ title: String, _ subtitle: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: symbol)
                .font(.title3)
                .foregroundStyle(Color.accentColor)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.headline)
                Text(subtitle).font(.subheadline).foregroundStyle(.secondary)
            }
        }
    }
}
