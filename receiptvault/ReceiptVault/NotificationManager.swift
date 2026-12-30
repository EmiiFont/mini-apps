import Foundation
import UserNotifications

/// Local notifications only — zero push servers, zero accounts.
nonisolated enum NotificationManager {
    static func status() async -> UNAuthorizationStatus {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }

    static func requestAuthorization() async -> Bool {
        let center = UNUserNotificationCenter.current()
        if let granted = try? await center.requestAuthorization(options: [.alert, .sound, .badge]) {
            return granted
        }
        return false
    }

    /// Schedules a local reminder for an item based on its lead time.
    /// Morning of deadline − lead days at 9:00 AM; if we're already inside
    /// the lead window (e.g., deadline in 2 days), schedules a helpful alert
    /// for 1 hour from now rather than skipping.
    static func schedule(for item: VaultItem) async {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [item.id.uuidString])

        guard item.remindBeforeDays > 0 else { return }
        let status = await status()
        guard status == .authorized || status == .provisional else { return }

        let calendar = Calendar.current
        let now = Date()
        let daysLeft = item.daysRemaining()
        guard daysLeft >= 0 else { return } // already expired

        let triggerDate: Date
        if daysLeft >= item.remindBeforeDays {
            let deadlineMorning = calendar.startOfDay(for: item.expiryDate)
            let leadDate = calendar.date(byAdding: .day, value: -item.remindBeforeDays, to: deadlineMorning)!
            var comps = calendar.dateComponents([.year, .month, .day], from: leadDate)
            comps.hour = 9
            comps.minute = 0
            triggerDate = calendar.date(from: comps) ?? now
        } else {
            triggerDate = now.addingTimeInterval(3600)
        }

        guard triggerDate > now else { return }

        let content = UNMutableNotificationContent()
        let dayWord = item.daysRemaining(asOf: triggerDate) == 1 ? "1 day" : "\(max(1, item.daysRemaining(asOf: triggerDate))) days"
        content.title = item.category == .returns ? "Return window closing soon" : "Warranty expiring soon"
        content.body = "\(item.name)\(item.merchant.isEmpty ? "" : " (\(item.merchant))") — \(dayWord) left."
        content.sound = .default
        content.userInfo = ["itemID": item.id.uuidString]

        let interval = triggerDate.timeIntervalSince(now)
        let request = UNNotificationRequest(
            identifier: item.id.uuidString,
            content: content,
            trigger: UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
        )
        try? await center.add(request)
    }

    static func cancel(for item: VaultItem) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [item.id.uuidString])
        UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: [item.id.uuidString])
    }

    static func sendTestNotification() async throws {
        let content = UNMutableNotificationContent()
        content.title = "Reminder test — Receipt Vault"
        content.body = "This is how your deadline reminders look. You're all set."
        content.sound = .default
        let request = UNNotificationRequest(
            identifier: "test-\(UUID().uuidString)",
            content: content,
            trigger: UNTimeIntervalNotificationTrigger(timeInterval: 10, repeats: false)
        )
        try await UNUserNotificationCenter.current().add(request)
    }
}
