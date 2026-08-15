<div align="center">

# FitNow iOS

**Tu fitness sin límites** — Plataforma que conecta atletas con gimnasios, entrenadores personales y clubes deportivos.

![Swift](https://img.shields.io/badge/Swift-5.9-FA7343?style=flat-square&logo=swift&logoColor=white)
![iOS](https://img.shields.io/badge/iOS-17+-000000?style=flat-square&logo=apple&logoColor=white)
![SwiftUI](https://img.shields.io/badge/SwiftUI-5.0-0071E3?style=flat-square&logo=swift&logoColor=white)
![Xcode](https://img.shields.io/badge/Xcode-15+-147EFB?style=flat-square&logo=xcode&logoColor=white)

</div>

---

## Tabla de contenidos

- [Descripción](#descripción)
- [Roles de usuario](#roles-de-usuario)
- [Funcionalidades](#funcionalidades)
- [Pantallas](#pantallas)
- [Planes y suscripción](#planes-y-suscripción)
- [Integración con la API](#integración-con-la-api)
- [Servicios](#servicios)
- [Sistema de diseño](#sistema-de-diseño)
  - [Paleta de colores](#paleta-de-colores)
  - [Tipografía](#tipografía)
  - [Sombras y elevación](#sombras-y-elevación)
  - [Border radius](#border-radius)
  - [Gradientes](#gradientes)
- [Interacciones y animaciones](#interacciones-y-animaciones)
- [Navegación y flujos](#navegación-y-flujos)
- [Setup](#setup)
- [Estructura del proyecto](#estructura-del-proyecto)
- [CI y tests](#ci-y-tests)

---

## Descripción

FitNow es una app iOS de fitness con **dark mode nativo**, diseño de alta fidelidad y 3 roles de usuario diferenciados. Es un cliente completo del [backend de FitNow](https://github.com/manuel-cosovschi/fitnow-api): cubre autenticación multi-rol, catálogo e inscripción a actividades, pagos, navegación GPS para correr con telemetría, un AI Coach, gamificación y administración de proveedores.

**Stack tecnológico:**
- SwiftUI + NavigationStack · arquitectura MVVM (ViewModels + Services)
- MapKit + CoreLocation (Run Navigator — dark mode, overlay de ruta, telemetría en vivo)
- HealthKit · StoreKit 2 (suscripción FitNow+) · App Intents + Widgets
- Sign in with Apple · biometría (Face ID / Touch ID) · Keychain
- Pagos: Stripe · MercadoPago · pagos in-app (StoreKit)
- Push notifications (APNs) · deep links · App Tracking Transparency
- Fuentes custom: DM Serif Display · JetBrains Mono
- Íconos: SF Symbols (nativo iOS)

---

## Roles de usuario

| Rol | Color de marca | Tab bar |
|---|---|---|
| **Atleta** | Azul `#1E90FF` | Home · Explorar · Run · Inscripciones · Perfil |
| **Proveedor** | Púrpura `#7B52F8` | Dashboard · Explorar · Perfil |
| **Admin** | Rojo `#FF3055` | Panel · Perfil |

---

## Funcionalidades

- **Autenticación multi-rol** — registro/login, Sign in with Apple, 2FA, biometría y tokens en Keychain.
- **Onboarding** — flujo de bienvenida para nuevos usuarios.
- **Actividades** — explorar, ver detalle, reseñas y feed de novedades por proveedor.
- **Inscripciones y check-in** — wizard de inscripción + check-in por **código QR** (escaneo y generación).
- **Pagos** — Stripe, MercadoPago, métodos guardados, reembolsos y suscripción **FitNow+** (StoreKit).
- **Running** — planner de rutas, navegador GPS con telemetría en vivo, preview de ruta y registro de sesiones. Gratis hasta 2 km por salida; sin tope con ⭐ FitNow+.
- **Gym** — sesiones de gimnasio, planes de entrenamiento y **AI Coach** (chat) + **form-check** asistido por IA (⭐ FitNow+).
- **Gamificación** — XP, badges, ranking e historial.
- **Analytics** — resúmenes de running y gimnasio, distribución muscular y streaks.
- **Favoritos, ofertas especiales y mensajería** in-app.
- **Integraciones nativas** — HealthKit, App Intents/Widgets, notificaciones push y deep links.

---

## Pantallas

| # | Pantalla | Rol | Descripción |
|---|---|---|---|
| 1 | **Splash** | Todos | Logo + wordmark + dots pulsantes → navega a Login |
| 2 | **Onboarding** | Todos | Flujo de bienvenida para nuevos usuarios |
| 3 | **Login / Registro** | Todos | Form card con role picker, Sign in with Apple, 2FA |
| 4 | **Home** | Atleta | Hero header, stats row, quick actions, promo banner, novedades |
| 5 | **Activity Hub / Explorar** | Atleta | Search + filter chips + lista de actividades por tipo |
| 6 | **Activity Detail** | Atleta | Hero, precio, cupos, reseñas, provider card, CTA sticky |
| 7 | **Enrollment Flow** | Atleta | Wizard Confirmar → Plan → Pagar → Success con confetti |
| 8 | **Mis Inscripciones / Detalle** | Atleta | Segmented Próximas/Pasadas/Todas + QR de check-in |
| 9 | **Calendario** | Atleta | Week strip + timeline con eventos por tipo |
| 10 | **Run Hub / Planner** | Atleta | Distance selector, presets, rutas seleccionables |
| 11 | **Run Navigator** | Atleta | Full-screen MapKit, HUD glass, hazard banner, métricas en vivo |
| 12 | **Gym Hub** | Atleta | Sesiones de gimnasio, sets y reroute asistido por IA |
| 13 | **Training Plan** | Atleta | Planes de entrenamiento generados |
| 14 | **Coach IA** | Atleta | Chat con el AI Coach (modo demo si la API corre en stub) |
| 15 | **Form Check** | Atleta | Análisis de técnica asistido por IA |
| 16 | **Gamificación** | Atleta | XP, badges, ranking e historial |
| 17 | **Analytics** | Atleta | Resúmenes de running/gym, distribución muscular, streaks |
| 18 | **Club Sports** | Atleta | Deportes de clubes |
| 19 | **Favoritos** | Atleta | Actividades guardadas |
| 20 | **Ofertas especiales** | Atleta | Descuentos y promos |
| 21 | **Mensajes** | Todos | Mensajería / notificaciones in-app |
| 22 | **FitNow+** | Atleta | Paywall de suscripción (StoreKit) |
| 23 | **Pagos guardados / Reembolsos** | Atleta | Métodos de pago y solicitud de reembolso |
| 24 | **Provider Dashboard** | Proveedor | Stats, activity list con fill bar, feed de novedades |
| 25 | **Trainer Bookings** | Proveedor | Reservas de entrenador |
| 26 | **Admin Panel** | Admin | Ofertas/Estadísticas/Usuarios/Proveedores, aprobación de contenido |
| 27 | **Perfil** | Todos | Avatar con borde gradiente, stats, settings, sign out |

---

## Planes y suscripción

La app tiene dos planes. El marketplace es gratis; lo que se paga es el Coach IA
y el running sin tope de distancia.

| | **FitNow** (gratis) | **FitNow+** |
|---|---|---|
| Gimnasios, entrenadores y clubes | ✅ | ✅ |
| Inscripciones, pagos y check-in | ✅ | ✅ |
| Running | hasta **2 km** por salida | sin límite |
| Coach IA y análisis con IA | — | ✅ |
| Rutinas y planes generados con IA | — | ✅ |

El tope del plan gratis está para que se pueda probar el módulo de running de
verdad antes de decidir si vale la pena pagarlo.

### Cómo funciona el gating

**La app no decide sola quién es premium.** StoreKit dice qué compró el usuario;
el backend valida el comprobante contra Apple y responde cuál es el plan.
`EntitlementsService` es la única fuente de verdad dentro de la app:

```swift
if EntitlementsService.shared.isPremium { … }
EntitlementsService.shared.runLimitMeters   // 2000 en free, nil en premium
```

Para bloquear una pantalla entera alcanza con envolverla:

```swift
var body: some View {
    PremiumGate(feature: .aiCoach) { chat }
}
```

Cuando lo bloqueado es solo una acción, se abre el paywall como hoja:

```swift
@State private var paywallFeature: PremiumFeature?
…
.premiumPaywall(feature: $paywallFeature)
```

Como red de contención, cualquier `402 PREMIUM_REQUIRED` del backend abre el
paywall solo, aunque la pantalla que hizo el pedido no lo maneje: `APIClient`
lo convierte en `APIError.premiumRequired` y publica `.premiumRequired`, que
escucha `MainTabView`.

### Comprar y restaurar

Después de comprar, el JWS de la transacción va a `POST /subscriptions/apple/verify`
y recién cuando el backend lo acepta se habilita algo. Si esa llamada falla, la
compra queda registrada en Apple pero el plan sigue en free y la app lo dice:
se recupera con **Restaurar compras**, que vuelve a canjear todas las
transacciones vigentes.

Ver [LANZAMIENTO.md](LANZAMIENTO.md) para el checklist de App Store.

---

## Integración con la API

La app consume el [backend de FitNow](https://github.com/manuel-cosovschi/fitnow-api) (REST sobre `/api`).

- **`APIClient.swift`** — capa HTTP central: arma requests, inyecta el `Authorization: Bearer`,
  decodifica respuestas y maneja errores.
- **`TokenStore.swift` / `KeychainService.swift`** — persistencia segura de access + refresh tokens
  y renovación automática del access token.
- **`AuthViewModel.swift`** — orquesta login/registro, Apple Sign In y 2FA.
- **ViewModels** (`ActivitiesViewModel`, `EnrollmentsViewModel`…) exponen el estado a las vistas
  siguiendo MVVM; los **Services** encapsulan cada dominio (pagos, IA, check-in, etc.).

> Los endpoints de IA del backend pueden correr en **modo stub**; en ese caso la app muestra
> una píldora de "demo" en las vistas de Coach IA y Form Check.

---

## Servicios

Capa de servicios (`*Service.swift`) que aísla integraciones y lógica de dominio:

| Servicio | Responsabilidad |
|---|---|
| `APIClient` | Cliente HTTP del backend |
| `KeychainService` · `TokenStore` | Tokens seguros y sesión |
| `AppleSignInService` · `BiometricService` | Login federado y Face ID / Touch ID |
| `PaymentService` · `MercadoPagoService` · `StoreKitService` | Pagos y suscripción FitNow+ |
| `CoachIAService` · `FormCheckService` | Features de IA |
| `EntitlementsService` | Plan vigente (free / FitNow+) y canje de compras |
| `LocationService` · `RunSessionTracker` | GPS y telemetría de running |
| `HealthKitService` | Sincronización con Salud |
| `CheckInService` | Check-in por QR |
| `HazardService` | Reporte/consulta de hazards en ruta |
| `NotificationsService` | Push (APNs) |
| `FavoritesService` | Favoritos |
| `WidgetDataService` · `FitNowAppIntents` | Widgets y App Intents |
| `ATTService` | App Tracking Transparency |
| `DeepLinkHandler` | Manejo de deep links |

---

## Sistema de diseño

### Paleta de colores

El diseño es **dark mode nativo**. No hay modo claro.

#### Brand / Accent

```swift
extension Color {
    // Primarios
    static let fnBlue    = Color(red: 0.12, green: 0.56, blue: 1.00)  // #1E90FF — azul eléctrico
    static let fnCobalt  = Color(red: 0.25, green: 0.41, blue: 0.88)  // #4169E1 — gradiente
    static let fnIce     = Color(red: 0.66, green: 0.78, blue: 0.98)  // #A8C7FA — azul claro

    // Semánticos
    static let fnGreen   = Color(red: 0.00, green: 0.90, blue: 0.46)  // #00E676 — éxito
    static let fnAmber   = Color(red: 1.00, green: 0.70, blue: 0.00)  // #FFB300 — warning
    static let fnCrimson = Color(red: 1.00, green: 0.19, blue: 0.33)  // #FF3055 — error/danger
    static let fnPurple  = Color(red: 0.48, green: 0.32, blue: 0.97)  // #7B52F8 — proveedor
}
```

#### Superficies

```swift
extension Color {
    static let fnBg       = Color(red: 0.04, green: 0.09, blue: 0.16)  // #0A1628 — fondo base
    static let fnSurface  = Color(red: 0.07, green: 0.13, blue: 0.25)  // #112240 — tarjeta
    static let fnElevated = Color(red: 0.10, green: 0.20, blue: 0.34)  // #1A3356 — elevado
    static let fnBorder   = Color(red: 0.14, green: 0.23, blue: 0.33)  // #243B55 — borde
}
```

#### Texto

```swift
extension Color {
    static let fnWhite = Color(red: 0.91, green: 0.94, blue: 0.996) // #E8F0FE — primario
    static let fnSlate = Color(red: 0.53, green: 0.60, blue: 0.67)  // #8899AA — secundario
    static let fnAsh   = Color(red: 0.27, green: 0.33, blue: 0.40)  // #445566 — placeholder
}
```

#### Colores semánticos por tipo de actividad

| Tipo | Color | Hex | Token |
|---|---|---|---|
| `trainer` | Amber | `#FFB300` | `fnAmber` |
| `gym` | Blue | `#1E90FF` | `fnBlue` |
| `club` | Purple | `#7B52F8` | `fnPurple` |
| `club_sport` | Green | `#00E676` | `fnGreen` |

---

### Tipografía

Fuentes custom requeridas en el bundle de Xcode: **DM Serif Display** y **JetBrains Mono** (Google Fonts). Fallback: `.serif` y `.monospacedDigit`.

```swift
// Display — títulos, wordmarks
Font.custom("DM Serif Display", size: 54)  // Hero / Splash
Font.custom("DM Serif Display", size: 34)  // Screen headers
Font.custom("DM Serif Display", size: 28)  // Section headers
Font.custom("DM Serif Display", size: 22)  // Sub-headers

// UI — cuerpo, labels, botones
Font.system(size: 16, weight: .bold)       // Botones primarios
Font.system(size: 14, weight: .semibold)   // Labels
Font.system(size: 13, weight: .medium)     // Subtítulos
Font.system(size: 11, weight: .regular)    // Captions / uppercase labels

// Mono — métricas, números, precios
Font.custom("JetBrains Mono", size: 72)    // Distance selector (Run Planner)
Font.custom("JetBrains Mono", size: 44)    // Total precio (Enrollment)
Font.custom("JetBrains Mono", size: 32)    // Precio grande
Font.custom("JetBrains Mono", size: 26)    // Dashboard métricas
Font.custom("JetBrains Mono", size: 20)    // Estadísticas
Font.custom("JetBrains Mono", size: 14)    // Precio lista
Font.custom("JetBrains Mono", size: 11)    // Labels pequeños
```

---

### Sombras y elevación

```swift
// Tarjeta genérica
.shadow(color: .black.opacity(0.25), radius: 16, x: 0, y: 4)

// Blue glow — botones CTA, acciones primarias
.shadow(color: Color.fnBlue.opacity(0.35), radius: 24, x: 0, y: 8)

// Green glow — confirmación, éxito
.shadow(color: Color.fnGreen.opacity(0.30), radius: 24, x: 0, y: 8)

// Red glow — danger, admin
.shadow(color: Color.fnCrimson.opacity(0.30), radius: 24, x: 0, y: 8)

// Purple glow — proveedor
.shadow(color: Color.fnPurple.opacity(0.30), radius: 24, x: 0, y: 8)
```

---

### Border radius

| Elemento | Radio | SwiftUI |
|---|---|---|
| Botones | 16 pt | `.cornerRadius(16)` |
| Tarjetas grandes | 20 pt | `.cornerRadius(20)` |
| Tarjetas chicas | 14 pt | `.cornerRadius(14)` |
| Badges / chips | ∞ | `.clipShape(Capsule())` |
| Íconos cuadrados | 12–14 pt | `.cornerRadius(12)` |
| Avatares | ∞ | `.clipShape(Circle())` |
| Splash logo | 28 pt | `.cornerRadius(28)` |
| Login form card | 24 pt | `.cornerRadius(24)` |

---

### Gradientes

```swift
// Primario — botones CTA, hero headers
LinearGradient(
    colors: [Color(hex: "#1E90FF"), Color(hex: "#4169E1")],
    startPoint: .topLeading, endPoint: .bottomTrailing
)

// Verde éxito — enrollment success, confirmaciones
LinearGradient(
    colors: [Color(hex: "#00E676"), Color(hex: "#00AA55")],
    startPoint: .topLeading, endPoint: .bottomTrailing
)

// Rojo danger — admin, acciones destructivas
LinearGradient(
    colors: [Color(hex: "#FF3055"), Color(hex: "#CC0033")],
    startPoint: .topLeading, endPoint: .bottomTrailing
)

// Proveedor
LinearGradient(
    colors: [Color(hex: "#7B52F8"), Color(hex: "#5533CC")],
    startPoint: .topLeading, endPoint: .bottomTrailing
)

// Trainer (amber)
LinearGradient(
    colors: [Color(hex: "#FFB300"), Color(hex: "#E65100")],
    startPoint: .topLeading, endPoint: .bottomTrailing
)
```

---

## Interacciones y animaciones

### ScaleButtonStyle — aplicar a TODOS los botones

```swift
struct ScaleButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1.0)
            .opacity(configuration.isPressed ? 0.88 : 1.0)
            .animation(
                .spring(response: 0.18, dampingFraction: 0.7),
                value: configuration.isPressed
            )
    }
}
```

### Entrada de pantallas (screen entry)

```swift
// En cada vista: .onAppear { appeared = true }
.opacity(appeared ? 1 : 0)
.offset(y: appeared ? 0 : 16)
.animation(
    .spring(response: 0.6, dampingFraction: 0.82).delay(staggerDelay),
    value: appeared
)
```

### Transición entre pantallas

Fade puro: `opacity 0 → 1`, duración 160 ms. **Sin slide.**

### Enrollment success — confetti

28 partículas con posición `x` aleatoria (20–80 % del ancho), delay aleatorio 0–0.6 s.
- Animación: `translateY(0) → 130 pt` + `rotate(0) → 720°`, 1.8 s ease-in
- Colores: `fnBlue`, `fnGreen`, `fnAmber`, `fnPurple`, `fnWhite`

### Splash dots pulsantes

3 dots azules, animación `.easeInOut(duration: 1.2)` con `.repeatForever(autoreverses: true)`, delays escalonados (0, 0.2, 0.4 s).

### Run Navigator — dot de usuario pulsante

Anillo exterior con `scaleEffect` 1.0 → 1.6 + `opacity` 1.0 → 0, `.easeInOut(duration: 1.4).repeatForever()`.

---

## Navegación y flujos

```
Splash (2.6 s)
  └─► Login / Registro
        ├─► Home  (Atleta)
        │     ├─► Explorar
        │     │     └─► Activity Detail
        │     │               └─► Enrollment Wizard (paso 1 → 2 → 3 → Success)
        │     │                         └─► Inscripciones | Home
        │     ├─► Run Planner
        │     │     └─► Run Navigator
        │     │               └─► Run Planner (Abandonar / Finalizar)
        │     ├─► Inscripciones
        │     ├─► Calendario
        │     └─► Perfil
        ├─► Provider Dashboard  (Proveedor)
        │     ├─► Explorar
        │     └─► Perfil
        └─► Admin Panel  (Admin)
              └─► Perfil
```

#### Tab bars por rol

| Rol | Tabs |
|---|---|
| Atleta | Home · Explorar · Run · Inscripciones · Perfil |
| Proveedor | Dashboard · Explorar · Perfil |
| Admin | Panel · Perfil |

---

## Setup

### Requisitos

- Xcode 16.3 (versión usada por el CI; 15+ debería funcionar)
- iOS 17+ deployment target
- Swift 5.9+

### Instalación

```bash
git clone https://github.com/manuel-cosovschi/fitnow-ios.git
cd fitnow-ios
open FitNow.xcodeproj
```

### Fuentes custom

Agregar al bundle de Xcode (`FitNow/Resources/Fonts/`):

1. Descargar desde Google Fonts:
   - [DM Serif Display](https://fonts.google.com/specimen/DM+Serif+Display)
   - [JetBrains Mono](https://fonts.google.com/specimen/JetBrains+Mono)
2. Arrastrar los archivos `.ttf` al grupo `Resources/Fonts` en Xcode
3. Marcar **Add to target: FitNow**
4. Verificar que estén declaradas en `Info.plist` bajo `UIAppFonts`:

```xml
<key>UIAppFonts</key>
<array>
    <string>DMSerifDisplay-Regular.ttf</string>
    <string>JetBrainsMono-Regular.ttf</string>
    <string>JetBrainsMono-Medium.ttf</string>
    <string>JetBrainsMono-SemiBold.ttf</string>
    <string>JetBrainsMono-Bold.ttf</string>
</array>
```

> Las fuentes ya están incluidas en el repo bajo `FitNow/Fonts/` y declaradas en `Info.plist`.

### MapKit (Run Navigator)

Agregar `NSLocationWhenInUseUsageDescription` en `Info.plist`.

Configuración del mapa:

```swift
let config = MKStandardMapConfiguration()
config.pointOfInterestFilter = .excludingAll
// Aplicar dark mode via colorScheme del entorno
```

---

## Estructura del proyecto

El target usa una organización **plana** dentro de `FitNow/` (los archivos no están en subcarpetas, salvo `Assets.xcassets` y `Fonts`). Agrupados por responsabilidad:

```
fitnow-ios/
├── FitNow.xcodeproj
├── FitNow/
│   ├── FitNowApp.swift              # @main · entrypoint
│   ├── RootView.swift · MainTabView.swift   # Routing por rol
│   ├── DesignSystem.swift           # Colors, Typography, Gradients, componentes
│   ├── Models.swift · RunModels.swift · GamificationModels.swift
│   │
│   ├── ── Auth ──
│   ├── LoginView.swift · OnboardingView.swift · TwoFactorView.swift
│   ├── AuthViewModel.swift
│   ├── AppleSignInService.swift · BiometricService.swift
│   ├── KeychainService.swift · TokenStore.swift
│   │
│   ├── ── Actividades / inscripciones ──
│   ├── ActivityHubView.swift · ActivitiesListView.swift · ActivitiesViewModel.swift
│   ├── ActivityDetailView.swift · ActivityDetailLoader.swift
│   ├── EnrollmentFlowView.swift · EnrollmentDetailView.swift
│   ├── MyEnrollmentsView.swift · EnrollmentsViewModel.swift
│   ├── CalendarView.swift · ClubSportsView.swift
│   ├── QRScannerView.swift · QRCodeView.swift · CheckInService.swift
│   │
│   ├── ── Running ──
│   ├── RunHubView.swift · RunPlannerView.swift · RunNavigatorView.swift
│   ├── RunRoutePreviewView.swift · RunSessionTracker.swift
│   ├── LocationService.swift · HazardService.swift
│   │
│   ├── ── Gym / IA ──
│   ├── GymHubView.swift · TrainingPlanView.swift
│   ├── CoachIAView.swift · CoachIAService.swift
│   ├── FormCheckView.swift · FormCheckService.swift
│   │
│   ├── ── Pagos ──
│   ├── PaymentService.swift · MercadoPagoService.swift · StoreKitService.swift
│   ├── FitNowPlusView.swift · SavedPaymentsView.swift · RefundView.swift
│   │
│   ├── ── Gamificación / analytics / social ──
│   ├── GamificationView.swift · AnalyticsView.swift
│   ├── FavoritesView.swift · FavoritesService.swift
│   ├── SpecialOffersView.swift · MessagesView.swift
│   │
│   ├── ── Proveedor / admin ──
│   ├── ProviderDashboardView.swift · TrainerBookingsView.swift · AdminView.swift
│   │
│   ├── ── Perfil / plataforma ──
│   ├── HomeView.swift · ProfileView.swift · SplashView.swift
│   ├── APIClient.swift · NotificationsService.swift · HealthKitService.swift
│   ├── DeepLinkHandler.swift · ATTService.swift
│   ├── FitNowAppIntents.swift · WidgetDataService.swift
│   │
│   ├── Assets.xcassets
│   ├── Fonts/                       # DM Serif Display · JetBrains Mono
│   └── Info.plist
├── FitNowTests/                     # Unit tests
└── FitNowUITests/                   # UI tests
```

> Los tokens del sistema de diseño (colores, tipografía, gradientes y componentes) viven en
> un único archivo **`DesignSystem.swift`**.

---

## CI y tests

- **GitHub Actions** (`.github/workflows/ci.yml`) — corre en `macos-15` con **Xcode 16.3**:
  resuelve dependencias SPM, hace **build** y corre los **tests** en cada push a `main`
  y en cada PR a `main`.
- **SwiftLint** configurado en `.swiftlint.yml`.
- Tests en `FitNowTests/` (unit) y `FitNowUITests/` (UI, incluyendo launch tests).

---

## Notas de diseño

- **Precio con gradiente:** En SwiftUI, el efecto `WebkitBackgroundClip: text` del HTML se logra con `.overlay(gradient).mask(Text(...))` sobre un `Text`.
- **Glass cards:** `ZStack` con `.background(.ultraThinMaterial)` + borde `fnBorder` 0.5 pt.
- **Borde izquierdo de tipo en ActivityCard:** `Rectangle().frame(width: 3).foregroundStyle(typeColor)` dentro de un `HStack` con el contenido.
- **Hero gradient overlay:** `LinearGradient` de `typeColor.opacity(0.22)` a `fnBg`, encima de la vista de fondo.

---

<div align="center">

*Diseño: FitNow Design System · Abril 2026*

</div>
