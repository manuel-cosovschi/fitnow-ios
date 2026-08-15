import Foundation
import Testing
@testable import FitNow

// MARK: - CheckInService Tests

struct CheckInServiceTests {

    @Test func parseQR_deepLink_returnsId() {
        let id = CheckInService.shared.parseQR("fitnow://checkin/42")
        #expect(id == 42)
    }

    @Test func parseQR_bareInt_returnsId() {
        let id = CheckInService.shared.parseQR("123")
        #expect(id == 123)
    }

    @Test func parseQR_invalidString_returnsNil() {
        let id = CheckInService.shared.parseQR("not-a-qr-code")
        #expect(id == nil)
    }

    @Test func parseQR_wrongScheme_returnsNil() {
        let id = CheckInService.shared.parseQR("https://example.com/checkin/7")
        #expect(id == nil)
    }

    @Test func parseQR_deepLinkMissingId_returnsNil() {
        let id = CheckInService.shared.parseQR("fitnow://checkin/")
        #expect(id == nil)
    }
}

// MARK: - WidgetDataService Tests

struct WidgetDataServiceTests {

    @Test func writeRead_roundtrip() {
        WidgetDataService.shared.write(level: 7, totalXP: 3500, streakDays: 14, userName: "Test")
        let entry = WidgetDataService.shared.read()
        // May return nil in test environment without App Group entitlement; guard for CI
        if let entry {
            #expect(entry.level == 7)
            #expect(entry.totalXP == 3500)
            #expect(entry.streakDays == 14)
        }
    }
}

// MARK: - FNWidgetEntry Codable Tests

struct FNWidgetEntryTests {

    @Test func encode_decode_preservesFields() throws {
        let original = FNWidgetEntry(level: 3, totalXP: 900, streakDays: 5, userName: "Ana", updatedAt: Date())
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(FNWidgetEntry.self, from: data)
        #expect(decoded.level == original.level)
        #expect(decoded.totalXP == original.totalXP)
        #expect(decoded.streakDays == original.streakDays)
        #expect(decoded.userName == original.userName)
    }
}

// MARK: - UserBadge sfSymbol Tests

struct UserBadgeTests {

    @Test func sfSymbol_knownIcon_returnsMappedSymbol() {
        let badge = UserBadge(id: 1, code: "run1", name: "Runner",
                              description: "", icon: "trophy",
                              category: "run", threshold: 1, earned_at: nil)
        #expect(badge.sfSymbol == "trophy.fill")
    }

    @Test func sfSymbol_unknownIcon_returnsDefault() {
        let badge = UserBadge(id: 2, code: "x", name: "X",
                              description: "", icon: "unknown-icon",
                              category: "misc", threshold: 0, earned_at: nil)
        #expect(badge.sfSymbol == "star.circle.fill")
    }
}

// MARK: - AdminStats Decodable Tests

struct AdminStatsTests {

    @Test func decode_fullPayload_succeeds() throws {
        let json = """
        {
            "total_users": 100,
            "total_providers": 20,
            "total_activities": 50,
            "total_enrollments": 300,
            "pending_offers": 3,
            "total_revenue": 15000.50
        }
        """.data(using: .utf8)!
        let stats = try JSONDecoder().decode(AdminStats.self, from: json)
        #expect(stats.total_users == 100)
        #expect(stats.total_revenue == 15000.50)
        #expect(stats.pending_offers == 3)
    }

    @Test func decode_partialPayload_succeeds() throws {
        let json = "{}".data(using: .utf8)!
        let stats = try JSONDecoder().decode(AdminStats.self, from: json)
        #expect(stats.total_users == nil)
        #expect(stats.total_revenue == nil)
    }
}

// MARK: - Entitlement / planes
//
// El contrato con el backend es lo que se rompe en silencio: si cambia una
// clave del JSON, la app degrada a plan gratis sin avisar y el usuario que pagó
// se queda sin las funciones. Estos tests fijan ese contrato.

struct EntitlementTests {

    private func decode(_ json: String) throws -> Entitlement {
        try JSONDecoder().decode(Entitlement.self, from: json.data(using: .utf8)!)
    }

    @Test func decode_premium_sinTopeDeDistancia() throws {
        let ent = try decode("""
        {
            "plan": "premium",
            "status": "active",
            "source": "apple",
            "product_id": "com.fitnow.plus.monthly",
            "expires_at": "2026-09-14T21:00:00.000Z",
            "auto_renew": true,
            "run_max_distance_m": null,
            "ai_enabled": true
        }
        """)
        #expect(ent.isPremium)
        #expect(ent.runMaxDistanceM == nil)
        #expect(ent.aiEnabled)
        #expect(ent.productId == "com.fitnow.plus.monthly")
        #expect(ent.expiresAt != nil)
    }

    @Test func decode_free_conTopeDeDosKm() throws {
        let ent = try decode("""
        {
            "plan": "free",
            "status": "none",
            "source": null,
            "expires_at": null,
            "run_max_distance_m": 2000,
            "ai_enabled": false
        }
        """)
        #expect(!ent.isPremium)
        #expect(ent.runMaxDistanceM == 2000)
        #expect(!ent.aiEnabled)
        #expect(ent.expiresAt == nil)
    }

    @Test func decode_sinAiEnabled_loDeduceDelPlan() throws {
        // Backend viejo que todavía no manda el campo: no se puede asumir que
        // la IA está habilitada solo porque falte la clave.
        let gratis  = try decode(#"{"plan": "free"}"#)
        let premium = try decode(#"{"plan": "premium"}"#)
        #expect(gratis.aiEnabled == false)
        #expect(premium.aiEnabled == true)
    }

    @Test func decode_fechaSinFraccionDeSegundo() throws {
        let ent = try decode("""
        {"plan": "premium", "expires_at": "2026-09-14T21:00:00Z"}
        """)
        #expect(ent.expiresAt != nil)
    }

    @Test func decode_fechaInvalida_noRompeElPlan() throws {
        // Una fecha que no se puede parsear no tiene que tirar abajo la
        // decodificación entera y dejar al usuario en gratis.
        let ent = try decode("""
        {"plan": "premium", "expires_at": "mañana"}
        """)
        #expect(ent.isPremium)
        #expect(ent.expiresAt == nil)
    }

    @Test func planGratisPorDefecto_tieneElTopeDeDosKm() {
        #expect(Entitlement.free.isPremium == false)
        #expect(Entitlement.free.runMaxDistanceM == 2000)
        #expect(Entitlement.free.aiEnabled == false)
    }
}

struct PlanCatalogTests {

    @Test func decode_catalogoDelBackend() throws {
        let json = """
        {
            "id": "premium",
            "name": "FitNow+",
            "tagline": "Coach IA y running sin límites",
            "product_ids": ["com.fitnow.plus.monthly", "com.fitnow.plus.annual"],
            "features": [
                {"key": "ai_coach", "label": "Coach IA", "included": true},
                {"key": "run_unlimited", "label": "Sin tope", "included": true}
            ]
        }
        """.data(using: .utf8)!
        let plan = try JSONDecoder().decode(SubscriptionPlan.self, from: json)
        #expect(plan.id == "premium")
        #expect(plan.productIds.count == 2)
        #expect(plan.features.first?.key == "ai_coach")
        #expect(plan.features.allSatisfy { $0.included })
    }

    @Test func featureNoIncluida_seDecodificaComoTal() throws {
        let json = #"{"key": "ai_coach", "label": "Coach IA", "included": false}"#
            .data(using: .utf8)!
        let feature = try JSONDecoder().decode(PlanFeature.self, from: json)
        #expect(feature.included == false)
        #expect(feature.id == "ai_coach")
    }
}

struct PremiumFeatureTests {

    @Test func mapeaLasClavesQueMandaElBackendEnEl402() {
        #expect(PremiumFeature.from(apiKey: "ai_coach") == .aiCoach)
        #expect(PremiumFeature.from(apiKey: "run_unlimited") == .runUnlimited)
        #expect(PremiumFeature.from(apiKey: "ai_run_analysis") == .aiRunAnalysis)
        #expect(PremiumFeature.from(apiKey: "ai_gym_plan") == .aiGymPlan)
        #expect(PremiumFeature.from(apiKey: "ai_training_plan") == .aiTrainingPlan)
        #expect(PremiumFeature.from(apiKey: "ai_form_check") == .aiFormCheck)
    }

    @Test func claveDesconocidaOAusente_devuelveNil() {
        #expect(PremiumFeature.from(apiKey: "otra_cosa") == nil)
        #expect(PremiumFeature.from(apiKey: nil) == nil)
    }

    @Test func todasLasFuncionesTienenTextoYIcono() {
        for feature in [PremiumFeature.aiCoach, .aiRunAnalysis, .aiFormCheck,
                        .aiGymPlan, .aiTrainingPlan, .runUnlimited] {
            #expect(!feature.title.isEmpty)
            #expect(!feature.pitch.isEmpty)
            #expect(!feature.icon.isEmpty)
        }
    }
}

struct RunPlanLimitTests {

    @Test func decode_topeAlcanzado() throws {
        let json = """
        {
            "plan": "free",
            "max_distance_m": 2000,
            "distance_m": 2000,
            "remaining_m": 0,
            "reached": true
        }
        """.data(using: .utf8)!
        let limit = try JSONDecoder().decode(RunPlanLimit.self, from: json)
        #expect(limit.reached)
        #expect(limit.maxDistanceM == 2000)
        #expect(limit.remainingM == 0)
    }

    @Test func decode_premiumSinTope() throws {
        let json = """
        {
            "plan": "premium",
            "max_distance_m": null,
            "distance_m": 12000,
            "remaining_m": null,
            "reached": false
        }
        """.data(using: .utf8)!
        let limit = try JSONDecoder().decode(RunPlanLimit.self, from: json)
        #expect(limit.maxDistanceM == nil)
        #expect(!limit.reached)
    }
}
