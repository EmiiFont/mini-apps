import StoreKit

/// StoreKit 2 wrapper for the single honest unlock (non-consumable).
/// Free tier stays fully functional: scan, preview, export with watermark.
@MainActor
final class StoreManager: ObservableObject {
    static let productID = "com.dominocode.fireupreps.unlock"

    @Published var unlocked = false
    @Published var product: Product?
    @Published var purchaseError: String?

    private var updatesTask: Task<Void, Never>?

    init() {
        updatesTask = listenForTransactions()
        Task {
            await loadProduct()
            await refreshUnlocked()
        }
    }

    deinit {
        updatesTask?.cancel()
    }

    func loadProduct() async {
        do {
            let products = try await Product.products(for: [Self.productID])
            product = products.first
        } catch {
            purchaseError = "Couldn't load the unlock. Check your connection."
        }
    }

    func purchase() async {
        guard let product else {
            await loadProduct()
            return
        }
        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                if case .verified(let transaction) = verification {
                    unlocked = true
                    await transaction.finish()
                } else {
                    purchaseError = "The purchase couldn't be verified."
                }
            case .userCancelled, .pending:
                break
            @unknown default:
                break
            }
        } catch {
            purchaseError = "Purchase failed. Try again."
        }
    }

    func restore() async {
        try? await AppStore.sync()
        await refreshUnlocked()
    }

    private func refreshUnlocked() async {
        var entitled = false
        for await result in Transaction.currentEntitlements {
            if case .verified(let transaction) = result,
               transaction.productID == Self.productID,
               transaction.revocationDate == nil {
                entitled = true
            }
        }
        unlocked = entitled
    }

    private func listenForTransactions() -> Task<Void, Never> {
        Task.detached {
            for await result in Transaction.updates {
                if case .verified(let transaction) = result {
                    await transaction.finish()
                    await self.refreshUnlocked()
                }
            }
        }
    }
}
