import Foundation
import Observation
import StoreKit

// MARK: - Modelos

/// Plan vigente del usuario según el backend. La app nunca decide sola si
/// alguien es premium: StoreKit dice qué compró y el servidor dice qué vale.
struct Entitlement: Decodable, Equatable {
    let plan: String
    let status: String?
    let source: String?
    let productId: String?
    let expiresAt: Date?
    let autoRenew: Bool?
    /// Metros que puede correr por salida. `nil` = sin tope (premium).
    let runMaxDistanceM: Int?
    let aiEnabled: Bool

    var isPremium: Bool { plan == "premium" }

    enum CodingKeys: String, CodingKey {
        case plan, status, source
        case productId        = "product_id"
        case expiresAt        = "expires_at"
        case autoRenew        = "auto_renew"
        case runMaxDistanceM  = "run_max_distance_m"
        case aiEnabled        = "ai_enabled"
    }

    /// Plan gratis: es el estado por defecto y el que se asume si algo falla.
    static let free = Entitlement(
        plan: "free", status: "none", source: nil, productId: nil,
        expiresAt: nil, autoRenew: nil,
        runMaxDistanceM: 2_000, aiEnabled: false
    )

    init(plan: String, status: String?, source: String?, productId: String?,
         expiresAt: Date?, autoRenew: Bool?, runMaxDistanceM: Int?, aiEnabled: Bool) {
        self.plan = plan
        self.status = status
        self.source = source
        self.productId = productId
        self.expiresAt = expiresAt
        self.autoRenew = autoRenew
        self.runMaxDistanceM = runMaxDistanceM
        self.aiEnabled = aiEnabled
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        plan      = try c.decode(String.self, forKey: .plan)
        status    = try c.decodeIfPresent(String.self, forKey: .status)
        source    = try c.decodeIfPresent(String.self, forKey: .source)
        productId = try c.decodeIfPresent(String.self, forKey: .productId)
        autoRenew = try c.decodeIfPresent(Bool.self, forKey: .autoRenew)
        runMaxDistanceM = try c.decodeIfPresent(Int.self, forKey: .runMaxDistanceM)
        aiEnabled = try c.decodeIfPresent(Bool.self, forKey: .aiEnabled) ?? (plan == "premium")

        if let iso = try c.decodeIfPresent(String.self, forKey: .expiresAt) {
            expiresAt = entIsoFrac.date(from: iso) ?? entIsoBasic.date(from: iso)
        } else {
            expiresAt = nil
        }
    }
}

// El backend serializa timestamptz con fracciones de segundo, pero no siempre:
// se prueban las dos formas, igual que en el resto de las pantallas.
private let entIsoFrac: ISO8601DateFormatter = {
    let f = ISO8601DateFormatter(); f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]; return f
}()
private let entIsoBasic: ISO8601DateFormatter = {
    let f = ISO8601DateFormatter(); f.formatOptions = [.withInternetDateTime]; return f
}()

/// Una función del catálogo de planes, tal como la describe el backend.
struct PlanFeature: Decodable, Identifiable, Equatable {
    let key: String
    let label: String
    let included: Bool
    var id: String { key }
}

/// Plan del catálogo (`GET /subscriptions/plans`). Los precios los pone la
/// tienda; acá solo viaja qué incluye cada uno.
struct SubscriptionPlan: Decodable, Identifiable, Equatable {
    let id: String
    let name: String
    let tagline: String
    let productIds: [String]
    let features: [PlanFeature]

    enum CodingKeys: String, CodingKey {
        case id, name, tagline, features
        case productIds = "product_ids"
    }
}

private struct PlanCatalogResponse: Decodable {
    let plans: [SubscriptionPlan]
}

private struct EntitlementResponse: Decodable {
    let entitlement: Entitlement
}

private struct SubscriptionStateResponse: Decodable {
    let entitlement: Entitlement
}

private struct AppleVerifyBody: Encodable {
    let signedTransaction: String
    let signedRenewalInfo: String?

    enum CodingKeys: String, CodingKey {
        case signedTransaction = "signed_transaction"
        case signedRenewalInfo = "signed_renewal_info"
    }
}

// MARK: - EntitlementsService

/// Fuente de verdad del plan dentro de la app. Todas las pantallas leen de acá
/// en vez de mirar StoreKit directo: así el gating sigue al backend, que es
/// quien valida el comprobante de compra.
@Observable
final class EntitlementsService {
    static let shared = EntitlementsService()

    private(set) var entitlement: Entitlement = .free
    private(set) var plans: [SubscriptionPlan] = []
    private(set) var isRefreshing = false
    private(set) var lastSyncError: String?

    private init() {}

    var isPremium: Bool { entitlement.isPremium }

    /// Tope de distancia por salida en metros, o `nil` si no hay tope.
    var runLimitMeters: Int? { entitlement.runMaxDistanceM }

    /// Tope en kilómetros, para los textos de la interfaz.
    var runLimitKm: Double? {
        guard let meters = runLimitMeters else { return nil }
        return Double(meters) / 1000
    }

    /// ¿Esta distancia (en metros) entra en el plan actual?
    func allowsDistance(_ meters: Int) -> Bool {
        guard let limit = runLimitMeters else { return true }
        return meters <= limit
    }

    var freePlan: SubscriptionPlan?    { plans.first { $0.id == "free" } }
    var premiumPlan: SubscriptionPlan? { plans.first { $0.id == "premium" } }

    // MARK: - Carga

    /// Relee el plan del usuario. Ante cualquier error deja el plan que ya
    /// tenía: perder la red no tiene que degradar a alguien que pagó.
    @MainActor
    func refresh() async {
        guard TokenStore.shared.isAuthenticated else {
            entitlement = .free
            return
        }
        isRefreshing = true
        defer { isRefreshing = false }

        do {
            let resp: SubscriptionStateResponse = try await APIClient.shared.request(
                "subscriptions/me", authorized: true
            )
            entitlement = resp.entitlement
            lastSyncError = nil
        } catch {
            lastSyncError = error.localizedDescription
        }
    }

    /// Catálogo para el paywall. Es público: se puede pedir sin sesión.
    @MainActor
    func loadPlans() async {
        guard plans.isEmpty else { return }
        do {
            let resp: PlanCatalogResponse = try await APIClient.shared.request("subscriptions/plans")
            plans = resp.plans
        } catch {
            // El paywall tiene un texto de respaldo, así que esto no es fatal.
            lastSyncError = error.localizedDescription
        }
    }

    /// Vuelve al plan gratis al cerrar sesión.
    @MainActor
    func reset() {
        entitlement = .free
        lastSyncError = nil
    }

    // MARK: - Canje de compras

    /// Manda a validar una transacción de StoreKit 2 y adopta el plan que
    /// devuelve el backend. Devuelve false si el servidor no la aceptó.
    ///
    /// Recibe el `VerificationResult` y no la transacción ya desenvuelta porque
    /// el JWS firmado —lo único que el backend puede verificar contra Apple—
    /// vive en el resultado de verificación, no en la transacción.
    @discardableResult
    @MainActor
    func syncApplePurchase(_ verification: VerificationResult<StoreKit.Transaction>) async -> Bool {
        guard TokenStore.shared.isAuthenticated else { return false }
        guard case .verified(let transaction) = verification else { return false }

        let body = AppleVerifyBody(
            signedTransaction: verification.jwsRepresentation,
            signedRenewalInfo: await Self.renewalInfoJWS(for: transaction)
        )

        do {
            let payload = try JSONEncoder().encode(body)
            let resp: EntitlementResponse = try await APIClient.shared.request(
                "subscriptions/apple/verify", method: "POST", body: payload, authorized: true
            )
            entitlement = resp.entitlement
            lastSyncError = nil
            return true
        } catch {
            lastSyncError = error.localizedDescription
            return false
        }
    }

    /// El renewal info firmado (fecha de baja, período de gracia) vive en el
    /// estado de la suscripción, no en la transacción. Es opcional: sin él el
    /// backend asume que la renovación automática sigue activa.
    private static func renewalInfoJWS(for transaction: StoreKit.Transaction) async -> String? {
        guard let status = await transaction.subscriptionStatus else { return nil }
        return status.renewalInfo.jwsRepresentation
    }
}
