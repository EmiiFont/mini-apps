import Foundation

@MainActor @Observable
final class VaultStore {
    private(set) var items: [VaultItem] = []
    var notificationStatus: Int = 0 // rawValue of UNAuthorizationStatus: 2 = authorized

    static let freeItemLimit = 5

    private let fileURL: URL

    init() {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("ReceiptVault", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        fileURL = dir.appendingPathComponent("items.json")
        load()
    }

    var canAddMore: Bool {
        unlockedOverride || items.count < Self.freeItemLimit
    }

    /// Set by the app from StoreManager entitlement; true bypasses the free cap.
    var unlockedOverride = false

    var sortedItems: [VaultItem] {
        items.sorted { $0.expiryDate < $1.expiryDate }
    }

    var urgentCount: Int {
        items.filter { $0.urgency == .soon }.count
    }

    var nextDeadline: VaultItem? {
        sortedItems.first { $0.daysRemaining() >= 0 }
    }

    func filteredItems(_ filter: VaultFilter, search: String) -> [VaultItem] {
        sortedItems.filter { item in
            let matchesFilter: Bool
            switch filter {
            case .all: matchesFilter = true
            case .urgent: matchesFilter = item.urgency == .soon
            case .returns: matchesFilter = item.category == .returns
            case .warranty: matchesFilter = item.category == .warranty
            case .expired: matchesFilter = item.urgency == .expired
            }
            guard matchesFilter else { return false }
            if search.isEmpty { return true }
            return item.name.localizedCaseInsensitiveContains(search)
                || item.merchant.localizedCaseInsensitiveContains(search)
                || item.notes.localizedCaseInsensitiveContains(search)
        }
    }

    func upsert(_ item: VaultItem) {
        if let idx = items.firstIndex(where: { $0.id == item.id }) {
            items[idx] = item
        } else {
            items.append(item)
        }
        save()
        Task {
            if item.remindBeforeDays > 0 { await NotificationManager.schedule(for: item) }
            else { NotificationManager.cancel(for: item) }
        }
    }

    func delete(_ item: VaultItem) {
        items.removeAll { $0.id == item.id }
        PhotoStore.delete(names: item.photoFilenames)
        NotificationManager.cancel(for: item)
        save()
    }

    func delete(at offsets: IndexSet, in visible: [VaultItem]) {
        for offset in offsets {
            delete(visible[offset])
        }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(items) {
            try? data.write(to: fileURL, options: .atomic)
        }
    }

    private func load() {
        guard let data = try? Data(contentsOf: fileURL),
              let decoded = try? JSONDecoder().decode([VaultItem].self, from: data) else { return }
        items = decoded
    }

    func refreshNotificationStatus() async {
        notificationStatus = await NotificationManager.status().rawValue
    }

    @discardableResult
    func requestNotifications() async -> Bool {
        let granted = await NotificationManager.requestAuthorization()
        notificationStatus = await NotificationManager.status().rawValue
        if granted {
            for item in items where item.remindBeforeDays > 0 {
                await NotificationManager.schedule(for: item)
            }
        }
        return granted
    }

    /// Seeds sample items on debug launch (`--demo`) so screenshots look real.
    func seedDemoItemsIfNeeded() {
        guard ProcessInfo.processInfo.arguments.contains("--demo"), items.isEmpty else { return }
        let now = Calendar.current.startOfDay(for: Date())
        func offset(_ days: Int) -> Date { Calendar.current.date(byAdding: .day, value: days, to: now)! }
        items = [
            VaultItem(id: UUID(), name: "Wireless headphones", merchant: "Best Buy", category: .returns,
                      purchaseDate: offset(-17), windowDays: 20, notes: "Order #882-4410 — keep original box",
                      photoFilenames: [], remindBeforeDays: 3),
            VaultItem(id: UUID(), name: "Leather jacket", merchant: "Nordstrom", category: .returns,
                      purchaseDate: offset(-16), windowDays: 30, notes: "Gift receipt in wallet",
                      photoFilenames: [], remindBeforeDays: 3),
            VaultItem(id: UUID(), name: "65\" OLED TV", merchant: "Costco", category: .warranty,
                      purchaseDate: offset(-20), windowDays: 730, notes: "Manufacturer warranty — Costco extends to 2 yrs",
                      photoFilenames: [], remindBeforeDays: 3),
            VaultItem(id: UUID(), name: "Robot vacuum", merchant: "Amazon", category: .warranty,
                      purchaseDate: offset(-120), windowDays: 365, notes: "Serial SV-9031",
                      photoFilenames: [], remindBeforeDays: 3),
        ]
        save()
    }
}
