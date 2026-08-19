import SwiftUI

// MARK: - Textos legales
//
// App Review exige que el paywall tenga links funcionales a los términos de uso
// y a la política de privacidad, y que los términos digan que la suscripción se
// renueva sola y cómo se cancela (guideline 3.1.2). Están acá, compartidos por
// el paywall y el perfil, para que no se desincronicen.

enum LegalDoc: String, Identifiable, CaseIterable {
    case terms
    case privacy

    var id: String { rawValue }

    var title: String {
        switch self {
        case .terms:   return "Términos de uso"
        case .privacy: return "Política de privacidad"
        }
    }
}

struct LegalDocView: View {
    let doc: LegalDoc

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                ForEach(sections, id: \.title) { section in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(section.title)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(.fnWhite)
                        Text(section.body)
                            .font(.system(size: 14))
                            .foregroundColor(.fnSlate)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.horizontal, 20)
                }

                Text("Última actualización: agosto 2026")
                    .font(.system(size: 12))
                    .foregroundColor(.fnAsh)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.top, 8)
                    .padding(.bottom, 40)
            }
            .padding(.top, 20)
        }
        .background(Color.fnBg)
        .navigationTitle(doc.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Color.fnBg, for: .navigationBar)
    }

    private var sections: [(title: String, body: String)] {
        switch doc {
        case .terms:   return Self.termsSections
        case .privacy: return Self.privacySections
        }
    }

    // MARK: - Términos de uso

    private static let termsSections: [(title: String, body: String)] = [
        ("1. Aceptación de los términos",
         "Al usar FitNow aceptás estos términos. Si no estás de acuerdo con alguna parte, no uses la aplicación."),

        ("2. Uso del servicio",
         "FitNow conecta personas con gimnasios, entrenadores y clubes deportivos, y ofrece herramientas de entrenamiento propias. El servicio se ofrece tal como está, sin garantía de disponibilidad continua."),

        ("3. Planes: FitNow y FitNow+",
         """
         El plan gratuito incluye el marketplace completo —buscar actividades, inscribirte, pagar y hacer check-in— más el módulo de running con un tope de 2 km por salida.

         FitNow+ agrega el Coach IA, el análisis de cada corrida con IA, las rutinas de gimnasio generadas con IA, la corrección de técnica y el running sin límite de distancia.
         """),

        ("4. Suscripción, renovación y cancelación",
         """
         FitNow+ es una suscripción de renovación automática. El precio y la duración de cada plan (mensual o anual) se muestran en la pantalla de suscripción antes de confirmar la compra.

         El pago se cobra a tu cuenta de Apple al confirmar. La suscripción se renueva sola salvo que la canceles al menos 24 horas antes del final del período en curso; la renovación se cobra dentro de las 24 horas previas al vencimiento.

         Podés administrar o cancelar la suscripción en Ajustes → tu nombre → Suscripciones. Cancelar corta la renovación siguiente: seguís teniendo FitNow+ hasta que termine el período que ya pagaste. Los períodos ya facturados no son reembolsables, salvo que corresponda por la política de reembolsos de Apple.
         """),

        ("5. Inscripciones y pagos a proveedores",
         "Las inscripciones a actividades de terceros se pagan por fuera de la suscripción, a través de la plataforma. Las políticas de cancelación y reembolso las define cada proveedor."),

        ("6. Salud y responsabilidad",
         "FitNow no brinda asesoramiento médico. Los planes, rutinas y recomendaciones —incluidos los generados con IA— son orientativos. Consultá a un profesional antes de empezar un programa de entrenamiento, y detenete si sentís dolor o malestar."),

        ("7. Contenido generado con IA",
         "Las respuestas del Coach IA y los análisis automáticos pueden contener errores. Revisalos con criterio propio y no los uses como única fuente para decisiones de salud."),

        ("8. Tu cuenta",
         "Sos responsable de la actividad de tu cuenta. Podés borrarla en cualquier momento desde Perfil → Borrar mi cuenta; el borrado es definitivo."),

        ("9. Modificaciones",
         "Podemos modificar estos términos. Si el cambio es importante, te avisamos dentro de la aplicación antes de que entre en vigencia."),
    ]

    // MARK: - Privacidad

    private static let privacySections: [(title: String, body: String)] = [
        ("Qué datos recolectamos",
         """
         • Cuenta: nombre, email y, si lo cargás, teléfono, foto y biografía.
         • Actividad física: tus corridas (recorrido, distancia, ritmo, desnivel), sesiones de gimnasio e inscripciones.
         • Ubicación: mientras usás el módulo de running, incluso con la app en segundo plano, para trazar el recorrido y avisarte de zonas reportadas como peligrosas.
         • Salud: si lo autorizás, leemos datos de Apple Health para calcular tu carga de entrenamiento, y escribimos tus entrenamientos ahí.
         • Uso: eventos básicos de la app para detectar errores.
         """),

        ("Para qué los usamos",
         "Para que la app funcione: mostrarte actividades cerca tuyo, registrar tus entrenamientos, generar planes y responder desde el Coach IA. No vendemos tus datos."),

        ("Con quién los compartimos",
         """
         • Proveedores de actividades: solo los datos de tu inscripción, para que puedan recibirte.
         • Procesadores de pago (Stripe, MercadoPago, Apple): manejan el cobro. No guardamos los datos de tu tarjeta.
         • Proveedor del modelo de IA: el texto de tu consulta y el contexto de tu entrenamiento, para generar la respuesta.
         """),

        ("Ubicación en segundo plano",
         "El seguimiento en segundo plano se activa solo cuando iniciás una corrida y se apaga al terminarla. Podés revocar el permiso desde Ajustes de iOS en cualquier momento; el resto de la app sigue funcionando."),

        ("Seguimiento publicitario",
         "Si aceptás el pedido de seguimiento de iOS, usamos ese permiso para medir campañas. Si lo rechazás, la app funciona exactamente igual."),

        ("Cuánto tiempo los guardamos",
         "Mientras tengas la cuenta activa. Al borrarla eliminamos tus datos personales y tus conversaciones con el Coach; conservamos los comprobantes de inscripciones pagadas, anonimizados, por las obligaciones fiscales que nos correspondan."),

        ("Tus derechos",
         "Podés ver y editar tus datos desde Perfil, y borrar tu cuenta desde Perfil → Borrar mi cuenta. Para cualquier otro pedido, escribinos a privacidad@fitnow.app."),

        ("Menores de edad",
         "FitNow no está dirigida a menores de 13 años y no recolectamos datos de ellos a sabiendas."),

        ("Contacto",
         "Dudas sobre privacidad: privacidad@fitnow.app"),
    ]
}

// MARK: - Fila reutilizable de links legales

/// Los dos links que App Review pide ver en el paywall.
struct LegalLinksRow: View {
    var body: some View {
        HStack(spacing: 6) {
            NavigationLink { LegalDocView(doc: .terms) } label: {
                Text(LegalDoc.terms.title)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.fnSlate)
                    .underline()
            }
            Text("·")
                .font(.system(size: 12))
                .foregroundColor(.fnAsh)
            NavigationLink { LegalDocView(doc: .privacy) } label: {
                Text(LegalDoc.privacy.title)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.fnSlate)
                    .underline()
            }
        }
    }
}
