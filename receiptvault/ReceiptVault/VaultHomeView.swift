import SwiftUI

struct VaultHomeView: View {
    @Environment(VaultStore.self) private var vault
    @Environment(StoreManager.self) private var store

    @State private var navigationPath = NavigationPath()
    @State private var filter: VaultFilter = .all
    @State private var searchText = ""
    @State private var showAdd = false
    @State private var showPaywall = false

    var body: some View {
        NavigationStack(path: $navigationPath) {
            content
                .navigationTitle("Receipt Vault")
                .searchable(text: $searchText, prompt: "Item, store, or note")
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Menu {
                            Picker("Filter", selection: $filter) {
                                ForEach(VaultFilter.allCases) { f in
                                    Label(f.rawValue, systemImage: iconFor(f)).tag(f)
                                }
                            }
                        } label: {
                            Label(filter == .all ? "Filter" : filter.rawValue,
                                  systemImage: filter == .all ? "line.3.horizontal.decrease.circle" : "line.3.horizontal.decrease.circle.fill")
                                .font(.body)
                        }
                        .accessibilityLabel("Filter receipts, current \(filter.rawValue)")
                    }
                    ToolbarItem(placement: .primaryAction) {
                        Button {
                            if vault.canAddMore {
                                showAdd = true
                            } else {
                                showPaywall = true
                            }
                        } label: {
                            Label("Add receipt", systemImage: "plus")
                        }
                    }
                }
                .navigationDestination(for: UUID.self) { id in
                    if let item = vault.items.first(where: { $0.id == id }) {
                        ItemDetailView(itemID: item.id)
                    }
                }
                .sheet(isPresented: $showAdd) {
                    AddEditItemView(item: nil)
                }
                .sheet(isPresented: $showPaywall) {
                    PaywallView()
                }
                .onAppear {
                    vault.seedDemoItemsIfNeeded()
                    let args = ProcessInfo.processInfo.arguments
                    if args.contains("--open-first"), let first = vault.sortedItems.first {
                        navigationPath.append(first.id)
                    }
                    if args.contains("--show-paywall") { showPaywall = true }
                    if args.contains("--show-add") { showAdd = true }
                }
                .onReceive(NotificationCenter.default.publisher(for: .openVaultItem)) { note in
                    if let id = note.object as? UUID {
                        navigationPath.append(id)
                    }
                }
                .onChange(of: store.unlocked) { _, unlocked in
                    vault.unlockedOverride = unlocked
                }
        }
    }

    @ViewBuilder
    private var content: some View {
        let visible = vault.filteredItems(filter, search: searchText)

        if vault.items.isEmpty {
            ContentUnavailableView {
                Label("Your vault is empty", systemImage: "wallet.pass.fill")
            } description: {
                Text("Snap a receipt, set its return window or warranty length, and never miss a deadline. Your first 5 items are free.")
            } actions: {
                Button("Add your first receipt") { showAdd = true }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
            }
        } else {
            List {
                if filter == .all && searchText.isEmpty {
                    Section {
                        SummaryCard(next: vault.nextDeadline, urgentCount: vault.urgentCount)
                            .listRowBackground(Color.clear)
                            .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 6, trailing: 0))
                            .listRowSeparator(.hidden)
                    }
                }

                Section {
                    ForEach(visible) { item in
                        NavigationLink(value: item.id) {
                            ItemRow(item: item)
                        }
                        .listRowBackground(Color(.secondarySystemGroupedBackground))
                    }
                    .onDelete { offsets in
                        vault.delete(at: offsets, in: visible)
                    }
                } header: {
                    if filter != .all {
                        Text(filter.rawValue)
                    }
                } footer: {
                    if !store.unlocked {
                        Text("Free plan: \(vault.items.count) of \(VaultStore.freeItemLimit) receipt slots used. Upgrade for unlimited items and claim PDFs.")
                            .font(.footnote)
                    }
                }
            }
            .listStyle(.insetGrouped)
            .overlay {
                if visible.isEmpty {
                    ContentUnavailableView.search(text: searchText)
                }
            }
        }
    }

    private func iconFor(_ f: VaultFilter) -> String {
        switch f {
        case .all: return "square.grid.2x2"
        case .urgent: return "clock.badge.exclamationmark"
        case .returns: return "arrow.uturn.left.circle"
        case .warranty: return "checkmark.shield"
        case .expired: return "archivebox"
        }
    }
}

struct SummaryCard: View {
    let next: VaultItem?
    let urgentCount: Int

    var body: some View {
        HStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(Color.accentColor.opacity(0.14))
                    .frame(width: 52, height: 52)
                Image(systemName: urgentCount > 0 ? "clock.badge.exclamationmark.fill" : "checkmark.shield.fill")
                    .font(.title2)
                    .foregroundStyle(urgentCount > 0 ? .orange : Color.accentColor)
            }
            VStack(alignment: .leading, spacing: 4) {
                if let next {
                    Text(next.urgency == .soon
                         ? "\(urgentCount) deadline\(urgentCount == 1 ? "" : "s") in the next 7 days"
                         : "All deadlines on track")
                        .font(.headline)
                    Text("Next up: \(next.name) — \(deadlinePhrase(next))")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                } else {
                    Text("No upcoming deadlines")
                        .font(.headline)
                }
            }
        }
        .padding()
        .background(Color.accentColor.opacity(0.08), in: .rect(cornerRadius: 16))
    }
}

struct ItemRow: View {
    let item: VaultItem

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: item.category.icon)
                .font(.title2)
                .foregroundStyle(Color.accentColor)
                .frame(width: 40, height: 40)
                .background(Color.accentColor.opacity(0.12), in: Circle())

            VStack(alignment: .leading, spacing: 4) {
                Text(item.name)
                    .font(.headline)
                    .lineLimit(1)
                Text(item.merchant.isEmpty ? item.category.label : "\(item.merchant) · \(item.category.label)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 4) {
                Text(countdownText(item))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(statusColor(item.urgency))
                Text(item.photoFilenames.isEmpty ? "No photo" : "\(item.photoFilenames.count) photo\(item.photoFilenames.count == 1 ? "" : "s")")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 6)
        .accessibilityElement(children: .combine)
    }

    private func countdownText(_ item: VaultItem) -> String {
        let d = item.daysRemaining()
        if d < 0 { return "Expired" }
        if d == 0 { return "Closes today" }
        return "\(d)d left"
    }
}

func statusColor(_ urgency: VaultItem.Urgency) -> Color {
    switch urgency {
    case .active: return Color(.label)
    case .soon: return .orange
    case .expired: return .secondary
    }
}

func deadlinePhrase(_ item: VaultItem) -> String {
    let d = item.daysRemaining()
    if d < 0 { return "expired" }
    if d == 0 { return "closes today" }
    return "\(d) days left"
}
