import SwiftUI

// MARK: - Gating de FitNow+
//
// El backend ya corta las funciones premium con 402, así que esto no es la
// barrera de seguridad: es para que el usuario entienda qué se está perdiendo
// en vez de chocarse con un error.

/// Envuelve una pantalla completa: si el plan no alcanza, muestra el candado
/// con el argumento de venta en lugar del contenido.
struct PremiumGate<Content: View>: View {
    let feature: PremiumFeature
    @ViewBuilder var content: () -> Content

    @State private var entitlements = EntitlementsService.shared

    var body: some View {
        if entitlements.isPremium {
            content()
        } else {
            PremiumLockedView(feature: feature)
        }
    }
}

/// Funciones que exigen FitNow+. Las claves son las mismas que manda el
/// backend en el 402, para poder encadenar una cosa con la otra.
enum PremiumFeature: String {
    case aiCoach        = "ai_coach"
    case aiRunAnalysis  = "ai_run_analysis"
    case aiFormCheck    = "ai_form_check"
    case aiGymPlan      = "ai_gym_plan"
    case aiTrainingPlan = "ai_training_plan"
    case runUnlimited   = "run_unlimited"

    var title: String {
        switch self {
        case .aiCoach:        return "Coach IA"
        case .aiRunAnalysis:  return "Análisis con IA"
        case .aiFormCheck:    return "Corrección de técnica"
        case .aiGymPlan:      return "Rutinas con IA"
        case .aiTrainingPlan: return "Planes a medida"
        case .runUnlimited:   return "Running sin límites"
        }
    }

    var pitch: String {
        switch self {
        case .aiCoach:
            return "Preguntale lo que quieras sobre tu entrenamiento, tu alimentación o tu descanso. Conoce tu historial de corridas y de gimnasio, así que las respuestas son sobre vos."
        case .aiRunAnalysis:
            return "Al terminar cada corrida te dice qué salió bien, dónde aflojaste el ritmo y cuánta carga venís acumulando, para que no te lesiones."
        case .aiFormCheck:
            return "Grabás una serie y la app te marca los errores de técnica cuadro por cuadro. Sentadillas, flexiones, plancha y peso muerto."
        case .aiGymPlan:
            return "Armá la rutina del día según el equipamiento que tengas a mano y el tiempo del que dispongas. Se reacomoda sola si una máquina está ocupada."
        case .aiTrainingPlan:
            return "Un plan de semanas completo, hecho para tu nivel y tu objetivo, que se ajusta según cómo venís respondiendo."
        case .runUnlimited:
            return "El plan gratis corre hasta 2 km por salida. Con FitNow+ no hay tope: entrená la distancia que quieras."
        }
    }

    var icon: String {
        switch self {
        case .aiCoach:        return "brain.head.profile"
        case .aiRunAnalysis:  return "waveform.path.ecg"
        case .aiFormCheck:    return "figure.strengthtraining.traditional"
        case .aiGymPlan:      return "dumbbell.fill"
        case .aiTrainingPlan: return "calendar.badge.clock"
        case .runUnlimited:   return "figure.run"
        }
    }

    /// Traduce la clave que manda el backend en el 402.
    static func from(apiKey: String?) -> PremiumFeature? {
        guard let apiKey else { return nil }
        return PremiumFeature(rawValue: apiKey)
    }
}

// MARK: - Pantalla de candado

struct PremiumLockedView: View {
    let feature: PremiumFeature
    @State private var appeared = false

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 22) {
                ZStack {
                    Circle()
                        .fill(Color.fnPurple.opacity(0.14))
                        .frame(width: 92, height: 92)
                    Image(systemName: feature.icon)
                        .font(.system(size: 36, weight: .semibold))
                        .foregroundColor(.fnPurple)
                }
                .padding(.top, 40)

                VStack(spacing: 10) {
                    Text(feature.title)
                        .font(.custom("DM Serif Display", size: 28))
                        .foregroundColor(.fnWhite)
                    Text(feature.pitch)
                        .font(.system(size: 15))
                        .foregroundColor(.fnSlate)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 28)

                NavigationLink {
                    FitNowPlusView(triggeredBy: feature.rawValue)
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "star.fill")
                            .font(.system(size: 15, weight: .semibold))
                        Text("Ver FitNow+")
                            .font(.system(size: 16, weight: .bold))
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(RoundedRectangle(cornerRadius: 16).fill(Color.fnPurple))
                }
                .buttonStyle(ScaleButtonStyle())
                .padding(.horizontal, 24)

                Text("El marketplace y el running hasta 2 km son gratis y siguen estando.")
                    .font(.system(size: 12))
                    .foregroundColor(.fnAsh)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
                    .padding(.bottom, 40)
            }
            .frame(maxWidth: .infinity)
            .opacity(appeared ? 1 : 0)
            .offset(y: appeared ? 0 : 16)
        }
        .background(Color.fnBg)
        .onAppear {
            withAnimation(.spring(response: 0.5)) { appeared = true }
        }
    }
}

// MARK: - Insignia y sheet

/// Chip "FitNow+" para marcar en las listas lo que es premium.
struct PremiumBadge: View {
    var compact = false

    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: "star.fill")
                .font(.system(size: compact ? 8 : 9, weight: .bold))
            Text("FitNow+")
                .font(.system(size: compact ? 9 : 10, weight: .bold))
        }
        .foregroundColor(.fnPurple)
        .padding(.horizontal, compact ? 6 : 8)
        .padding(.vertical, compact ? 2 : 3)
        .background(Color.fnPurple.opacity(0.14), in: Capsule())
    }
}

extension View {
    /// Abre el paywall como hoja. Para cuando la pantalla tiene que seguir
    /// visible y lo único bloqueado es una acción puntual.
    func premiumPaywall(feature: Binding<PremiumFeature?>) -> some View {
        sheet(item: Binding(
            get: { feature.wrappedValue.map { PremiumSheetItem(feature: $0) } },
            set: { feature.wrappedValue = $0?.feature }
        )) { item in
            NavigationStack {
                FitNowPlusView(triggeredBy: item.feature.rawValue)
            }
        }
    }
}

private struct PremiumSheetItem: Identifiable {
    let feature: PremiumFeature
    var id: String { feature.rawValue }
}
