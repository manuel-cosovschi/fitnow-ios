import SwiftUI
import StoreKit

// MARK: - FitNow+ Paywall
//
// Muestra la comparativa real de los dos planes. El contenido de cada uno lo
// manda el backend (`GET /subscriptions/plans`), así que si mañana cambia qué
// entra en cada plan no hay que sacar una versión nueva de la app. El texto de
// respaldo cubre el caso de arrancar sin red.

struct FitNowPlusView: View {
    /// Función que disparó el paywall (ai_coach, run_unlimited, …). Se usa para
    /// encabezar la pantalla con el motivo concreto por el que llegó acá.
    var triggeredBy: String? = nil

    @Environment(\.dismiss) private var dismiss
    @State private var sk = StoreKitService.shared
    @State private var entitlements = EntitlementsService.shared
    @State private var selectedProductId = FNProductID.plusAnnual
    @State private var isPurchasing = false
    @State private var showSuccess = false

    private var isPremium: Bool { entitlements.isPremium }

    var body: some View {
        ZStack {
            Color.fnBg.ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 0) {
                    heroBanner

                    if let reason = Self.reasonCopy(for: triggeredBy), !isPremium {
                        reasonCard(reason)
                            .padding(.horizontal, 20)
                            .padding(.top, 20)
                    }

                    planComparison
                        .padding(.horizontal, 20)
                        .padding(.top, 24)

                    if !isPremium {
                        planPicker
                            .padding(.horizontal, 20)
                            .padding(.top, 24)
                    }

                    ctaButtons
                        .padding(.horizontal, 20)
                        .padding(.top, 20)

                    if !isPremium {
                        restoreButton.padding(.top, 12)
                    }

                    renewalNote
                        .padding(.horizontal, 24)
                        .padding(.top, 16)

                    LegalLinksRow()
                        .padding(.top, 12)
                        .padding(.bottom, 40)
                }
            }
        }
        .navigationTitle("FitNow+")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Color.fnBg, for: .navigationBar)
        .task {
            await entitlements.loadPlans()
            await sk.load()
            await entitlements.refresh()
        }
        .alert("¡Bienvenido a FitNow+!", isPresented: $showSuccess) {
            Button("Continuar") { dismiss() }
        } message: {
            Text("Tu suscripción está activa. Ya tenés el Coach IA y el running sin límite de distancia.")
        }
        .alert("No se pudo completar", isPresented: Binding(
            get: { sk.purchaseError != nil },
            set: { if !$0 { sk.clearError() } }
        )) {
            Button("OK", role: .cancel) { sk.clearError() }
        } message: {
            Text(sk.purchaseError ?? "")
        }
    }

    // MARK: - Hero

    private var heroBanner: some View {
        ZStack(alignment: .bottom) {
            LinearGradient(
                colors: [Color.fnPurple.opacity(0.85), Color.fnBg],
                startPoint: .top, endPoint: .bottom
            )
            .frame(height: 200)

            VStack(spacing: 8) {
                Image(systemName: "star.fill")
                    .font(.system(size: 38, weight: .bold))
                    .foregroundColor(.white)
                    .shadow(color: .fnPurple, radius: 20)
                Text("FitNow+")
                    .font(.custom("DM Serif Display", size: 34))
                    .foregroundColor(.white)
                if isPremium {
                    Text("ACTIVO")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(.fnGreen)
                        .padding(.horizontal, 12).padding(.vertical, 4)
                        .background(Color.fnGreen.opacity(0.18), in: Capsule())
                } else {
                    Text("Coach IA y running sin límites")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(.white.opacity(0.9))
                }
            }
            .padding(.bottom, 22)
        }
    }

    private func reasonCard(_ text: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "lock.open.fill")
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(.fnPurple)
            Text(text)
                .font(.system(size: 14, weight: .medium))
                .foregroundColor(.fnWhite)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(Color.fnPurple.opacity(0.12), in: RoundedRectangle(cornerRadius: 14))
    }

    // MARK: - Comparativa de planes

    private var planComparison: some View {
        VStack(spacing: 16) {
            planCard(
                title: entitlements.freePlan?.name ?? "FitNow",
                subtitle: entitlements.freePlan?.tagline ?? "El marketplace completo, gratis",
                accent: .fnBlue,
                badge: isPremium ? nil : "TU PLAN",
                features: entitlements.freePlan?.features ?? Self.fallbackFree
            )
            planCard(
                title: entitlements.premiumPlan?.name ?? "FitNow+",
                subtitle: entitlements.premiumPlan?.tagline ?? "Coach IA y running sin límites",
                accent: .fnPurple,
                badge: isPremium ? "TU PLAN" : nil,
                features: entitlements.premiumPlan?.features ?? Self.fallbackPremium
            )
        }
    }

    private func planCard(title: String, subtitle: String, accent: Color,
                          badge: String?, features: [PlanFeature]) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.system(size: 17, weight: .bold))
                        .foregroundColor(.fnWhite)
                    Text(subtitle)
                        .font(.system(size: 12))
                        .foregroundColor(.fnSlate)
                }
                Spacer()
                if let badge {
                    Text(badge)
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(accent)
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(accent.opacity(0.16), in: Capsule())
                }
            }

            VStack(spacing: 10) {
                ForEach(features) { feature in
                    HStack(spacing: 10) {
                        Image(systemName: feature.included ? "checkmark.circle.fill" : "xmark.circle")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(feature.included ? accent : .fnAsh)
                        Text(feature.label)
                            .font(.system(size: 13))
                            .foregroundColor(feature.included ? .fnWhite : .fnAsh)
                            .strikethrough(!feature.included, color: .fnAsh)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                }
            }
        }
        .padding(18)
        .background(Color.fnSurface, in: RoundedRectangle(cornerRadius: 18))
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(accent.opacity(badge != nil ? 0.5 : 0.18), lineWidth: badge != nil ? 1.5 : 0.5)
        )
    }

    // MARK: - Selección de precio

    private var planPicker: some View {
        VStack(spacing: 12) {
            if sk.isLoading && sk.products.isEmpty {
                ProgressView().tint(.fnPurple).padding(.vertical, 20)
            } else if sk.products.isEmpty {
                Text("No pudimos cargar los precios. Revisá tu conexión e intentá de nuevo.")
                    .font(.system(size: 13))
                    .foregroundColor(.fnSlate)
                    .multilineTextAlignment(.center)
            } else {
                if let annual = sk.annualProduct {
                    priceCard(product: annual, badge: "Ahorrás 30%")
                }
                if let monthly = sk.monthlyProduct {
                    priceCard(product: monthly, badge: nil)
                }
            }
        }
    }

    private func priceCard(product: Product, badge: String?) -> some View {
        let selected = selectedProductId == product.id
        return Button { selectedProductId = product.id } label: {
            HStack(spacing: 14) {
                ZStack {
                    Circle()
                        .strokeBorder(selected ? Color.fnPurple : Color.fnBorder, lineWidth: 2)
                        .frame(width: 22, height: 22)
                    if selected {
                        Circle().fill(Color.fnPurple).frame(width: 12, height: 12)
                    }
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(product.displayName)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.fnWhite)
                    // App Review pide que la duración del período esté a la vista.
                    Text(Self.periodLabel(for: product))
                        .font(.system(size: 12))
                        .foregroundColor(.fnSlate)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 1) {
                    Text(product.displayPrice)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(selected ? .fnPurple : .fnWhite)
                    if let b = badge {
                        Text(b)
                            .font(.system(size: 9, weight: .bold))
                            .foregroundColor(.fnGreen)
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(Color.fnGreen.opacity(0.14), in: Capsule())
                    }
                }
            }
            .padding(16)
            .background(Color.fnSurface, in: RoundedRectangle(cornerRadius: 16))
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(selected ? Color.fnPurple : Color.fnBorder.opacity(0.4), lineWidth: selected ? 1.5 : 0.5)
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - CTA

    private var ctaButtons: some View {
        Group {
            if isPremium {
                VStack(spacing: 12) {
                    Label("Suscripción activa", systemImage: "checkmark.circle.fill")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.fnGreen)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Color.fnGreen.opacity(0.10), in: RoundedRectangle(cornerRadius: 16))

                    if let expires = entitlements.entitlement.expiresAt {
                        Text(entitlements.entitlement.autoRenew == false
                             ? "Se cancela el \(Self.dateLabel(expires))"
                             : "Se renueva el \(Self.dateLabel(expires))")
                            .font(.system(size: 12))
                            .foregroundColor(.fnSlate)
                    }

                    Link("Administrar suscripción",
                         destination: URL(string: "https://apps.apple.com/account/subscriptions")!)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(.fnPurple)
                }
            } else {
                Button {
                    Task { await doPurchase() }
                } label: {
                    Group {
                        if isPurchasing {
                            ProgressView().tint(.white)
                        } else {
                            Text("Empezar con FitNow+")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundColor(.white)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(RoundedRectangle(cornerRadius: 16).fill(Color.fnPurple))
                }
                .buttonStyle(ScaleButtonStyle())
                .disabled(isPurchasing || sk.products.isEmpty)
            }
        }
    }

    private func doPurchase() async {
        guard let product = sk.products.first(where: { $0.id == selectedProductId })
                         ?? sk.products.first else { return }
        isPurchasing = true
        let success = await sk.purchase(product)
        isPurchasing = false
        if success { showSuccess = true }
    }

    // MARK: - Footer

    private var restoreButton: some View {
        Button("Restaurar compras") {
            Task { await sk.restorePurchases() }
        }
        .font(.system(size: 13))
        .foregroundColor(.fnSlate)
    }

    private var renewalNote: some View {
        Text("La suscripción se renueva automáticamente salvo que la canceles al menos 24 horas antes de que termine el período en curso. Podés cancelarla cuando quieras desde Ajustes de tu cuenta de Apple.")
            .font(.system(size: 11))
            .foregroundColor(.fnAsh)
            .multilineTextAlignment(.center)
    }

    // MARK: - Copys

    /// Por qué el usuario terminó en el paywall.
    private static func reasonCopy(for feature: String?) -> String? {
        switch feature {
        case "ai_coach":         return "El Coach IA es parte de FitNow+. Preguntale lo que quieras sobre tu entrenamiento, con tu historial como contexto."
        case "ai_run_analysis":  return "El análisis de cada corrida con IA es parte de FitNow+."
        case "ai_form_check":    return "La corrección de técnica con IA es parte de FitNow+."
        case "ai_gym_plan":      return "Las rutinas de gimnasio generadas con IA son parte de FitNow+."
        case "ai_training_plan": return "Los planes de entrenamiento a medida son parte de FitNow+."
        case "run_unlimited":    return "El plan gratis corre hasta 2 km por salida. Con FitNow+ no hay tope de distancia."
        default:                 return nil
        }
    }

    private static func periodLabel(for product: Product) -> String {
        guard let period = product.subscription?.subscriptionPeriod else { return product.description }
        switch period.unit {
        case .month: return period.value == 1 ? "Renovación mensual" : "Cada \(period.value) meses"
        case .year:  return period.value == 1 ? "Renovación anual"   : "Cada \(period.value) años"
        case .week:  return period.value == 1 ? "Renovación semanal" : "Cada \(period.value) semanas"
        case .day:   return period.value == 1 ? "Renovación diaria"  : "Cada \(period.value) días"
        @unknown default: return product.description
        }
    }

    private static func dateLabel(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "es_AR")
        f.dateFormat = "d 'de' MMMM"
        return f.string(from: date)
    }

    // Respaldo si el catálogo del backend no llegó (primera apertura sin red).
    private static let fallbackFree: [PlanFeature] = [
        PlanFeature(key: "marketplace",   label: "Gimnasios, entrenadores y clubes",  included: true),
        PlanFeature(key: "enrollments",   label: "Inscripciones, pagos y check-in",   included: true),
        PlanFeature(key: "run_limited",   label: "Running hasta 2 km por salida",     included: true),
        PlanFeature(key: "run_unlimited", label: "Running sin límite de distancia",   included: false),
        PlanFeature(key: "ai_coach",      label: "Coach IA",                          included: false),
    ]

    private static let fallbackPremium: [PlanFeature] = [
        PlanFeature(key: "marketplace",     label: "Todo lo del plan gratis",           included: true),
        PlanFeature(key: "run_unlimited",   label: "Running sin límite de distancia",   included: true),
        PlanFeature(key: "ai_coach",        label: "Coach IA con tu historial",         included: true),
        PlanFeature(key: "ai_run_analysis", label: "Análisis de cada corrida con IA",   included: true),
        PlanFeature(key: "ai_gym_plan",     label: "Rutinas de gimnasio con IA",        included: true),
    ]
}
