import SwiftUI
import UserNotifications

extension Notification.Name {
    static let openVaultItem = Notification.Name("openVaultItem")
}

/// Routes taps on local reminder notifications back into the Vault list.
final class NotificationTapRouter: NSObject, UNUserNotificationCenterDelegate {
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound])
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        let raw = response.notification.request.content.userInfo["itemID"] as? String
        if let raw, let id = UUID(uuidString: raw) {
            DispatchQueue.main.async {
                NotificationCenter.default.post(name: .openVaultItem, object: id)
            }
        }
        completionHandler()
    }
}

@main
struct ReceiptVaultApp: App {
    @State private var vault = VaultStore()
    @State private var store = StoreManager()
    private let tapRouter = NotificationTapRouter()

    private static let symbolsToVerify = ["arrow.up.left.and.arrow.down.right", "arrow.uturn.left.circle.fill", "checkmark.shield.fill", "xmark.circle.fill", "clock.badge.exclamationmark.fill", "checkmark.shield", "wallet.pass.fill", "arrow.uturn.left.circle", "archivebox", "square.grid.2x2", "clock.badge.exclamationmark", "line.3.horizontal.decrease.circle", "line.3.horizontal.decrease.circle.fill", "plus", "gearshape.fill", "doc.viewfinder", "photo.on.rectangle", "receipt.fill", "doc.richtext", "banknote", "iphone", "icloud.slash", "photo.badge.checkmark", "lock.open", "checkmark.seal.fill", "checkmark.circle.fill", "square.and.arrow.up"]

    private func runSymbolVerifierIfRequested() {
        if ProcessInfo.processInfo.arguments.contains("--verify-symbols") {
            let missing = Self.symbolsToVerify.filter { UIImage(systemName: $0) == nil }
            print("SYMBOL_CHECK_RESULT: missing=\(missing) total=\(Self.symbolsToVerify.count)")
            fflush(stdout)
            exit(0)
        }
    }


    init() {
        UNUserNotificationCenter.current().delegate = tapRouter
    }

    var body: some Scene {
        WindowGroup {
            RootTabs()
                .environment(vault)
                .onAppear { runSymbolVerifierIfRequested() }
                .environment(store)
                .tint(.accentColor)
                .onAppear {
                    vault.unlockedOverride = store.unlocked
                    vault.seedDemoItemsIfNeeded()
                    if ProcessInfo.processInfo.arguments.contains("--seed-photo-demo") {
                        // Debug screenshot state only
                        Task {
                            if let demoPhoto = makeDemoReceiptImage(),
                               let names = try? await PhotoStore.saveImages([demoPhoto]) as [String] {
                                var first = vault.items[0]
                                first.photoFilenames = names
                                vault.upsert(first)
                            }
                        }
                    }
                }
        }
    }
}

@MainActor
private func makeDemoReceiptImage() -> UIImage? {
    let size = CGSize(width: 1000, height: 1600)
    let fmt = UIGraphicsImageRendererFormat()
    fmt.scale = 1
    return UIGraphicsImageRenderer(size: size, format: fmt).image { ctx in
        UIColor.white.setFill()
        ctx.fill(CGRect(origin: .zero, size: size))
        UIColor(white: 0.2, alpha: 1).setFill()
        let lines: [(String, CGFloat)] = [
            ("BEST BUY — SAMPLE RECEIPT", 130),
            ("Store #1042   Date: \(Date().formatted(date: .abbreviated, time: .omitted))", 220),
            ("Wireless Headphones        $199.99", 360),
            ("Protection plan                0.00", 430),
            ("Subtotal                    $199.99", 540),
            ("Tax                           $16.00", 610),
            ("TOTAL                       $215.99", 700),
            ("Return within 30 days with receipt.", 880),
        ]
        for (text, y) in lines {
            (text as NSString).draw(at: CGPoint(x: 80, y: y), withAttributes: [
                .font: UIFont.monospacedSystemFont(ofSize: 30, weight: .regular),
                .foregroundColor: UIColor.black
            ])
        }
    }
}

struct RootTabs: View {
    @State private var selection = ProcessInfo.processInfo.arguments.contains("--show-settings") ? 1 : 0

    var body: some View {
        TabView(selection: $selection) {
            Tab("Vault", systemImage: "wallet.pass.fill", value: 0) {
                VaultHomeView()
            }
            Tab("Settings", systemImage: "gearshape.fill", value: 1) {
                SettingsView()
            }
        }
    }
}
