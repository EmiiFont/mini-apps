import StoreKit

@MainActor @Observable
final class StoreManager {
    static let productID = "com.dominocode.receiptvault.pro"

    private(set) var unlocked = false
    var product: Product?
    var purchaseError: String?

    private var updatesTask: Task<Void, Never>?

    init() {
        updatesTask = listenForTransactions()
        Task {
            await loadProduct()
            await refreshUnlocked()
        }
    }

    func loadProduct() async {
        do {
            product = try await Product.products(for: [Self.productID]).first
        } catch {
            purchaseError = "Couldn't load the price. Check your connection and retry."
        }
    }

    func purchase() async {
        if product == nil { await loadProduct() }
        guard let product else {
            purchaseError = "Price unavailable right now. Please try again."
            return
        }
        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                if case .verified(let tx) = verification {
                    unlocked = true
                    await tx.finish()
                } else {
                    purchaseError = "The purchase could not be verified."
                }
            case .userCancelled, .pending:
                break
            @unknown default:
                break
            }
        } catch {
            purchaseError = "Purchase failed. Please try again."
        }
    }

    func restore() async {
        try? await AppStore.sync()
        await refreshUnlocked()
    }

    private func refreshUnlocked() async {
        var entitled = false
        for await result in Transaction.currentEntitlements {
            if case .verified(let tx) = result,
               tx.productID == Self.productID,
               tx.revocationDate == nil {
                entitled = true
            }
        }
        unlocked = entitled
    }

    private func listenForTransactions() -> Task<Void, Never> {
        Task.detached { [weak self] in
            for await result in Transaction.updates {
                if case .verified(let tx) = result {
                    await tx.finish()
                    await self?.refreshUnlocked()
                }
            }
        }
    }
}
