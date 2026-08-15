import SwiftUI

struct MainTabView: View {
    @EnvironmentObject private var auth: AuthViewModel
    @Environment(\.scenePhase) private var scenePhase
    @State private var selectedTab = 0
    @State private var messagesVM  = MessagesViewModel()
    // Red de contención: si alguna pantalla pide algo premium sin manejarlo,
    // el 402 del backend abre igual el paywall desde acá.
    @State private var paywallFeature: PremiumFeature?

    var body: some View {
        TabView(selection: $selectedTab) {
            HomeView()
                .tabItem {
                    Label("Inicio",
                          systemImage: selectedTab == 0 ? "house.fill" : "house")
                }
                .tag(0)

            NavigationStack { ActivitiesListView() }
                .tabItem { Label("Explorar", systemImage: "magnifyingglass") }
                .tag(1)

            NavigationStack { RunPlannerView() }
                .tabItem {
                    Label("Run",
                          systemImage: selectedTab == 2 ? "figure.run" : "figure.walk")
                }
                .tag(2)

            NavigationStack { MyEnrollmentsView() }
                .tabItem {
                    Label("Inscripciones",
                          systemImage: selectedTab == 3
                                        ? "list.bullet.rectangle.fill"
                                        : "list.bullet.rectangle")
                }
                .tag(3)

            NavigationStack { MessagesView() }
                .tabItem {
                    Label("Mensajes",
                          systemImage: selectedTab == 4 ? "bell.fill" : "bell")
                }
                .badge(messagesVM.unreadCount > 0 ? messagesVM.unreadCount : 0)
                .tag(4)

            ProfileView()
                .tabItem {
                    Label("Perfil",
                          systemImage: selectedTab == 5 ? "person.circle.fill" : "person.circle")
                }
                .tag(5)
        }
        .tint(.fnBlue)
        .task {
            await messagesVM.load()
            await EntitlementsService.shared.refresh()
        }
        // Al volver del fondo puede haber cambiado la suscripción (se renovó,
        // se canceló, se compró en otro dispositivo).
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            Task { await EntitlementsService.shared.refresh() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .premiumRequired)) { note in
            guard paywallFeature == nil else { return }
            paywallFeature = PremiumFeature.from(apiKey: note.userInfo?["feature"] as? String) ?? .aiCoach
        }
        .premiumPaywall(feature: $paywallFeature)
    }
}
