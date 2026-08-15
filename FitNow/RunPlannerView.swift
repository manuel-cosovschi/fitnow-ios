import SwiftUI
import Combine
import CoreLocation
import MapKit

private let MDP_FALLBACK = CLLocationCoordinate2D(latitude: -38.0055, longitude: -57.5426)

// ─────────────────────────────────────────────────────────────────────────────
// MARK: - RunPlannerView
// ─────────────────────────────────────────────────────────────────────────────

// Perfiles de pesos que entiende el planificador del backend.
private let PLANNER_PROFILES: [(key: String, label: String, icon: String)] = [
    ("seguridad",   "Seguridad",   "shield.fill"),
    ("equilibrado", "Equilibrado", "scale.3d"),
    ("distancia",   "Distancia",   "arrow.left.and.right"),
]

struct RunPlannerView: View {
    @State private var distanceKm: Double = 5
    @State private var profile: String = "equilibrado"
    @State private var generating = false
    @State private var error: String?
    @State private var options: [RunRouteOption] = []
    @State private var bag = Set<AnyCancellable>()
    @State private var appeared = false
    @State private var showReportSheet = false
    @State private var paywallFeature: PremiumFeature?
    @State private var entitlements = EntitlementsService.shared

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 24) {
                // Distance selector card
                distanceSelectorCard
                    .opacity(appeared ? 1 : 0)
                    .offset(y: appeared ? 0 : 20)
                    .animation(.spring(response: 0.5).delay(0.05), value: appeared)

                // Generate button
                FitNowButton(
                    title: "Generar rutas",
                    icon: "arrow.triangle.2.circlepath",
                    gradient: FNGradient.run,
                    isLoading: generating,
                    isDisabled: generating
                ) {
                    generate()
                }
                .opacity(appeared ? 1 : 0)
                .animation(.spring(response: 0.5).delay(0.10), value: appeared)

                // Reporte rápido de zona (alimenta el planificador y avisa a otros corredores)
                Button {
                    showReportSheet = true
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "exclamationmark.bubble.fill")
                            .font(.system(size: 13, weight: .bold))
                        Text("Reportar una zona peligrosa acá")
                            .font(.system(size: 13, weight: .semibold))
                    }
                    .foregroundColor(.fnSecondary)
                }
                .buttonStyle(ScaleButtonStyle())
                .opacity(appeared ? 1 : 0)
                .animation(.spring(response: 0.5).delay(0.12), value: appeared)

                // Error
                if let e = error {
                    HStack(spacing: 10) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundColor(.fnSecondary)
                        Text(e)
                            .font(.system(size: 14))
                            .foregroundColor(.fnSecondary)
                    }
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: 12).fill(Color.fnSecondary.opacity(0.10)))
                    .transition(.opacity)
                }

                // Route options
                if !options.isEmpty {
                    routeOptionsSection
                } else if !generating {
                    hintCard
                        .opacity(appeared ? 1 : 0)
                        .animation(.spring(response: 0.5).delay(0.15), value: appeared)
                }
            }
            .padding(20)
            .padding(.bottom, 20)
        }
        .background(Color.fnBg)
        .navigationTitle("Rutas de running")
        .navigationBarTitleDisplayMode(.large)
        .onAppear {
            LocationService.shared.start()
            clampDistanceToPlan()
            withAnimation(.spring(response: 0.55).delay(0.05)) { appeared = true }
        }
        // Si la suscripción cambia con la pantalla abierta (recién comprada o
        // vencida), el selector se reacomoda al plan nuevo.
        .onChange(of: entitlements.runLimitMeters) { _, _ in clampDistanceToPlan() }
        .sheet(isPresented: $showReportSheet) {
            HazardReportSheet()
        }
        .premiumPaywall(feature: $paywallFeature)
    }

    // MARK: - Tope del plan

    /// Tope en km del plan actual, o nil si es premium.
    private var limitKm: Double? { entitlements.runLimitKm }

    /// El slider llega hasta donde llega el plan: no tiene sentido dejar elegir
    /// una distancia que el backend va a rechazar.
    private var distanceRange: ClosedRange<Double> {
        guard let limit = limitKm else { return 2...100 }
        // El tope lo fija el backend. El extremo inferior se calcula a partir de
        // él para que el rango siga siendo válido aunque algún día baje de 1 km:
        // un ClosedRange invertido revienta el Slider.
        return min(1, limit / 2)...limit
    }

    private var distanceStep: Double { limitKm == nil ? 1 : 0.5 }

    private var quickDistances: [Double] {
        guard let limit = limitKm else { return [5, 10, 21, 42] }
        return [1, limit / 2 + 0.5, limit].filter { $0 <= limit }
    }

    private func kmLabel(_ km: Double) -> String {
        km == km.rounded() ? String(Int(km)) : String(format: "%.1f", km)
    }

    /// Encaja la distancia elegida dentro del rango del plan. Sin esto, alguien
    /// que venía de premium con 21 km seleccionados vería el slider fuera de escala.
    private func clampDistanceToPlan() {
        let range = distanceRange
        if distanceKm < range.lowerBound { distanceKm = range.lowerBound }
        if distanceKm > range.upperBound { distanceKm = range.upperBound }
    }

    // MARK: - Distance Selector Card

    private var distanceSelectorCard: some View {
        VStack(spacing: 20) {
            // Distance display
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Distancia objetivo")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(.fnSlate)
                        .textCase(.uppercase)
                        .tracking(0.5)
                    HStack(alignment: .lastTextBaseline, spacing: 4) {
                        Text(kmLabel(distanceKm))
                            .font(.custom("DM Serif Display", size: 52))
                            .foregroundStyle(FNGradient.run)
                        Text("km")
                            .font(.system(size: 22, weight: .bold))
                            .foregroundColor(.fnSlate)
                            .padding(.bottom, 6)
                    }
                }
                Spacer()
                // Activity estimate
                VStack(alignment: .trailing, spacing: 4) {
                    Text("~\(estimatedTime)")
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                    Text("estimado")
                        .font(.system(size: 11))
                        .foregroundColor(.fnSlate.opacity(0.7))
                    Text("~\(estimatedCalories) kcal")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(.fnYellow)
                }
            }

            // Custom slider
            VStack(spacing: 8) {
                Slider(value: $distanceKm, in: distanceRange, step: distanceStep)
                    .tint(.fnCyan)
                    .animation(.spring(response: 0.3), value: distanceKm)

                HStack {
                    Text("\(kmLabel(distanceRange.lowerBound)) km")
                        .font(.system(size: 11))
                        .foregroundColor(.fnSlate.opacity(0.7))
                    Spacer()
                    Text("\(kmLabel(distanceRange.upperBound)) km")
                        .font(.system(size: 11))
                        .foregroundColor(.fnSlate.opacity(0.7))
                }
            }

            // Quick distance buttons
            HStack(spacing: 8) {
                ForEach(quickDistances, id: \.self) { km in
                    Button {
                        withAnimation(.spring(response: 0.3)) { distanceKm = km }
                    } label: {
                        Text("\(kmLabel(km))k")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(distanceKm == km ? .white : .fnSlate)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(
                                Capsule()
                                    .fill(distanceKm == km
                                          ? AnyShapeStyle(FNGradient.run)
                                          : AnyShapeStyle(Color.white.opacity(0.1)))
                            )
                    }
                    .buttonStyle(ScaleButtonStyle())
                }
            }

            // Upsell del tope: solo aparece en el plan gratis.
            if let limit = limitKm {
                Button { paywallFeature = .runUnlimited } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "lock.open.fill")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(.fnPurple)
                        Text("¿Corrés más de \(kmLabel(limit)) km? FitNow+ saca el tope")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(.fnWhite)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(.fnSlate)
                    }
                    .padding(12)
                    .background(Color.fnPurple.opacity(0.10), in: RoundedRectangle(cornerRadius: 12))
                }
                .buttonStyle(ScaleButtonStyle())
            }

            // Profile selector: se manda al backend para ajustar los pesos del planner
            VStack(alignment: .leading, spacing: 8) {
                Text("Prioridad de la ruta")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(.fnSlate)
                    .textCase(.uppercase)
                    .tracking(0.5)
                    .frame(maxWidth: .infinity, alignment: .leading)
                HStack(spacing: 8) {
                    ForEach(PLANNER_PROFILES, id: \.key) { p in
                        Button {
                            withAnimation(.spring(response: 0.3)) { profile = p.key }
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: p.icon)
                                    .font(.system(size: 11, weight: .bold))
                                Text(p.label)
                                    .font(.system(size: 12, weight: .bold))
                            }
                            .foregroundColor(profile == p.key ? .white : .fnSlate)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 9)
                            .background(
                                Capsule()
                                    .fill(profile == p.key
                                          ? AnyShapeStyle(FNGradient.run)
                                          : AnyShapeStyle(Color.white.opacity(0.1)))
                            )
                        }
                        .buttonStyle(ScaleButtonStyle())
                    }
                }
            }
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 22)
                .fill(Color.fnSurface)
                .overlay(
                    RoundedRectangle(cornerRadius: 22)
                        .stroke(Color.fnCyan.opacity(0.2), lineWidth: 1)
                )
        )
        .fnShadowColored(.fnCyan)
    }

    // MARK: - Route Options

    private var routeOptionsSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeader(title: "Rutas sugeridas")

            ForEach(Array(options.enumerated()), id: \.element.id) { index, opt in
                NavigationLink {
                    RunRoutePreviewView(option: opt)
                } label: {
                    routeOptionCard(opt, index: index)
                }
                .buttonStyle(ScaleButtonStyle())
                .transition(.asymmetric(
                    insertion: .push(from: .bottom).combined(with: .opacity),
                    removal: .opacity
                ))
            }
        }
    }

    private func routeOptionCard(_ opt: RunRouteOption, index: Int) -> some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(FNGradient.run)
                    .frame(width: 46, height: 46)
                Text("\(index + 1)")
                    .font(.custom("DM Serif Display", size: 20))
                    .foregroundColor(.white)
            }
            .fnShadowColored(.fnCyan)

            VStack(alignment: .leading, spacing: 4) {
                Text(opt.label)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(.white)
                Text(opt.rationale)
                    .font(.system(size: 12))
                    .foregroundColor(.fnSlate)
                    .lineLimit(2)
                HStack(spacing: 6) {
                    Image(systemName: "arrow.triangle.swap")
                        .font(.system(size: 10))
                        .foregroundColor(.fnCyan)
                    Text(distanceLabel(opt.distance_m))
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.fnCyan)
                }
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(.fnSlate.opacity(0.7))
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 18)
                .fill(Color.fnSurface)
                .overlay(
                    RoundedRectangle(cornerRadius: 18)
                        .stroke(Color.fnCyan.opacity(0.15), lineWidth: 1)
                )
        )
        .fnShadow()
    }

    // MARK: - Hint Card

    private var hintCard: some View {
        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(FNGradient.run)
                    .frame(width: 64, height: 64)
                    .fnShadowColored(.fnCyan)
                Image(systemName: "figure.run")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundColor(.white)
            }
            Text("Generá tu ruta")
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .foregroundColor(.white)
            Text("Seleccioná la distancia que querés correr y generá rutas personalizadas desde tu ubicación actual.")
                .font(.system(size: 14))
                .foregroundColor(.fnSlate)
                .multilineTextAlignment(.center)
        }
        .padding(28)
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(Color.fnSurface)
        )
    }

    // MARK: - Helpers

    private var estimatedTime: String {
        let minutes = Int(distanceKm / 0.1) // ~6 min/km
        if minutes >= 60 {
            return "\(minutes / 60)h \(minutes % 60)min"
        }
        return "\(minutes) min"
    }

    private var estimatedCalories: Int {
        Int(distanceKm * 60) // ~60 kcal/km
    }

    private func distanceLabel(_ meters: Int) -> String {
        if meters < 1000 { return "\(meters) m" }
        return String(format: "%.1f km", Double(meters) / 1000.0)
    }

    private func generate() {
        generating = true; error = nil
        withAnimation { options = [] }
        let origin = LocationService.shared.lastLocation?.coordinate ?? MDP_FALLBACK
        let body: [String: Any] = [
            "origin_lat": origin.latitude,
            "origin_lng": origin.longitude,
            "distance_m": Int(distanceKm * 1000),
            "profile": profile,
            // hora actual: el backend la usa para el modo nocturno
            "when": ISO8601DateFormatter().string(from: Date())
        ]
        let data = try! JSONSerialization.data(withJSONObject: body)
        APIClient.shared.requestPublisher("run/routes", method: "POST", body: data, authorized: true)
            .sink { completion in
                self.generating = false
                if case .failure(let e) = completion {
                    // 402: el backend rechazó la distancia por el plan. Se abre
                    // el paywall en vez de mostrar un error suelto.
                    if let api = e as? APIError, api.isPremiumRequired {
                        self.paywallFeature = .runUnlimited
                    } else {
                        self.error = e.localizedDescription
                    }
                }
            } receiveValue: { (resp: RunRoutesResponse) in
                withAnimation(.spring(response: 0.5)) { self.options = resp.items }
            }
            .store(in: &bag)
    }
}
