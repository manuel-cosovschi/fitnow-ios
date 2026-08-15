import StoreKit
import Observation

// MARK: - Product IDs

enum FNProductID {
    static let plusMonthly = "com.fitnow.plus.monthly"
    static let plusAnnual  = "com.fitnow.plus.annual"
    static let all: [String] = [plusMonthly, plusAnnual]
}

// MARK: - StoreKitService

@Observable
final class StoreKitService {
    static let shared = StoreKitService()

    private(set) var products: [Product] = []
    private(set) var isPlusActive = false
    private(set) var isLoading = false
    private(set) var purchaseError: String?

    private var transactionUpdatesTask: Task<Void, Never>?

    private init() {
        transactionUpdatesTask = Task { await listenForTransactions() }
    }

    deinit { transactionUpdatesTask?.cancel() }

    // Limpia el error de compra.
    func clearError() { purchaseError = nil }

    // MARK: - Load products

    // Carga los productos de suscripción.
    func load() async {
        isLoading = true
        defer { isLoading = false }
        do {
            products = try await Product.products(for: FNProductID.all)
                .sorted { $0.price < $1.price }
        } catch {
            purchaseError = error.localizedDescription
        }
        await refreshPurchaseStatus()
    }

    // MARK: - Purchase

    @discardableResult
    // Compra la suscripción FitNow+.
    func purchase(_ product: Product) async -> Bool {
        purchaseError = nil
        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                let transaction = try checkVerified(verification)
                // El backend valida el comprobante contra Apple antes de
                // habilitar nada: si eso falla, la compra no sirve todavía.
                let synced = await EntitlementsService.shared.syncApplePurchase(transaction)
                await transaction.finish()
                await refreshPurchaseStatus()
                if !synced {
                    purchaseError = "La compra se hizo pero no pudimos activarla. "
                                  + "Probá con «Restaurar compras» en un momento."
                    return false
                }
                return true
            case .userCancelled:
                return false
            case .pending:
                return false
            @unknown default:
                return false
            }
        } catch {
            purchaseError = error.localizedDescription
            return false
        }
    }

    // MARK: - Restore

    // Restaura compras anteriores.
    func restorePurchases() async {
        do {
            try await AppStore.sync()
            await syncEntitlementsWithBackend()
            await refreshPurchaseStatus()
            await EntitlementsService.shared.refresh()
        } catch {
            purchaseError = error.localizedDescription
        }
    }

    /// Vuelve a mandar al backend las compras que Apple reconoce para esta
    /// cuenta. Es lo que hace que una suscripción comprada en otro dispositivo
    /// (o antes de reinstalar) recupere el plan premium.
    func syncEntitlementsWithBackend() async {
        for await result in Transaction.currentEntitlements {
            guard let transaction = try? checkVerified(result),
                  FNProductID.all.contains(transaction.productID) else { continue }
            await EntitlementsService.shared.syncApplePurchase(transaction)
        }
    }

    // MARK: - Helpers

    // Chequea si tenés la suscripción activa.
    private func refreshPurchaseStatus() async {
        var hasActive = false
        for await result in Transaction.currentEntitlements {
            guard let transaction = try? checkVerified(result) else { continue }
            if FNProductID.all.contains(transaction.productID) {
                hasActive = true
            }
        }
        isPlusActive = hasActive
    }

    // Escucha las compras que llegan de Apple (renovaciones, compras hechas
    // fuera de la app, Ask to Buy aprobado más tarde).
    private func listenForTransactions() async {
        for await result in Transaction.updates {
            guard let transaction = try? checkVerified(result) else { continue }
            if FNProductID.all.contains(transaction.productID) {
                await EntitlementsService.shared.syncApplePurchase(transaction)
            }
            await transaction.finish()
            await refreshPurchaseStatus()
        }
    }

    // Verifica que una compra sea auténtica de Apple.
    private func checkVerified<T>(_ result: VerificationResult<T>) throws -> T {
        switch result {
        case .unverified: throw StoreError.failedVerification
        case .verified(let value): return value
        }
    }

    var monthlyProduct: Product? { products.first { $0.id == FNProductID.plusMonthly } }
    var annualProduct:  Product? { products.first { $0.id == FNProductID.plusAnnual  } }
}

enum StoreError: LocalizedError {
    case failedVerification
    var errorDescription: String? { "La compra no pudo ser verificada." }
}
