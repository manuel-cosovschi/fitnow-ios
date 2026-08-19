import SwiftUI
import SafariServices

// ─────────────────────────────────────────────────────────────────────────────
// Cómo cobra el proveedor.
//
// Con la cuenta de MercadoPago conectada, el pago de sus actividades le entra
// directo y FitNow se lleva la comisión automáticamente. Sin conectar, cobra
// FitNow y él pide un retiro por CBU que hay que liquidar a mano.
//
// La conexión es un OAuth: se abre el navegador, el proveedor autoriza en
// MercadoPago y vuelve a la app por deep link.
// ─────────────────────────────────────────────────────────────────────────────

struct PayoutAccountStatus: Decodable {
    /// false = la plataforma todavía no configuró su aplicación de MercadoPago.
    let available: Bool
    let connected: Bool
    let status: String
    let externalUserId: String?
    let liveMode: Bool?
    let connectedAt: String?

    enum CodingKeys: String, CodingKey {
        case available, connected, status
        case externalUserId = "external_user_id"
        case liveMode       = "live_mode"
        case connectedAt    = "connected_at"
    }

    static let unknown = PayoutAccountStatus(
        available: false, connected: false, status: "not_connected",
        externalUserId: nil, liveMode: nil, connectedAt: nil
    )
}

private struct AuthorizationURLResponse: Decodable {
    let authorizationUrl: String
    enum CodingKeys: String, CodingKey { case authorizationUrl = "authorization_url" }
}

@MainActor
final class ProviderPayoutsViewModel: ObservableObject {
    @Published var status: PayoutAccountStatus = .unknown
    @Published var loading = true
    @Published var working = false
    @Published var error: String?

    func load() async {
        loading = true
        defer { loading = false }
        do {
            status = try await APIClient.shared.request("payments/mercadopago/status", authorized: true)
        } catch {
            self.error = error.localizedDescription
        }
    }

    /// Pide la URL de autorización. La pantalla la abre en el navegador.
    func authorizationURL() async -> URL? {
        working = true
        defer { working = false }
        do {
            let resp: AuthorizationURLResponse = try await APIClient.shared.request(
                "payments/mercadopago/connect", authorized: true
            )
            return URL(string: resp.authorizationUrl)
        } catch {
            self.error = error.localizedDescription
            return nil
        }
    }

    func disconnect() async {
        working = true
        defer { working = false }
        do {
            let _: SimpleOK = try await APIClient.shared.request(
                "payments/mercadopago/connect", method: "DELETE", authorized: true
            )
            await load()
        } catch {
            self.error = error.localizedDescription
        }
    }
}

struct ProviderPayoutsView: View {
    @StateObject private var vm = ProviderPayoutsViewModel()
    @State private var authorization: AuthorizationTarget?
    @State private var showDisconnectConfirm = false

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 20) {
                if vm.loading {
                    ProgressView().tint(.fnPurple).padding(.top, 60)
                } else {
                    statusCard
                    howItWorks
                    actions
                }
            }
            .padding(20)
        }
        .background(Color.fnBg)
        .navigationTitle("Cómo cobrás")
        .navigationBarTitleDisplayMode(.large)
        .task { await vm.load() }
        // Al volver de MercadoPago la app se reabre por deep link; recargar acá
        // hace que el estado nuevo aparezca sin que el proveedor toque nada.
        .onReceive(NotificationCenter.default.publisher(for: .payoutAccountChanged)) { _ in
            Task { await vm.load() }
        }
        .sheet(item: $authorization) { target in
            SafariView(url: target.url)
                .ignoresSafeArea()
        }
        .confirmationDialog("¿Desconectar MercadoPago?", isPresented: $showDisconnectConfirm, titleVisibility: .visible) {
            Button("Desconectar", role: .destructive) { Task { await vm.disconnect() } }
            Button("Cancelar", role: .cancel) {}
        } message: {
            Text("Los cobros nuevos van a entrar a la cuenta de FitNow y vas a tener que pedir el retiro por CBU. Lo que ya cobraste no se toca.")
        }
        .alert("Algo salió mal", isPresented: Binding(
            get: { vm.error != nil }, set: { if !$0 { vm.error = nil } }
        )) {
            Button("OK", role: .cancel) { vm.error = nil }
        } message: {
            Text(vm.error ?? "")
        }
    }

    // MARK: - Estado

    private var statusCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill((vm.status.connected ? Color.fnGreen : Color.fnAmber).opacity(0.16))
                        .frame(width: 44, height: 44)
                    Image(systemName: vm.status.connected ? "checkmark.circle.fill" : "clock.badge.exclamationmark")
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundColor(vm.status.connected ? .fnGreen : .fnAmber)
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text(vm.status.connected ? "Cobrás directo" : "Cobrás con retiro")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundColor(.fnWhite)
                    Text(vm.status.connected
                         ? "El dinero te entra a tu cuenta de MercadoPago"
                         : "El dinero lo cobra FitNow y lo retirás por CBU")
                        .font(.system(size: 13))
                        .foregroundColor(.fnSlate)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }

            if vm.status.connected, let id = vm.status.externalUserId {
                Divider().overlay(Color.fnBorder.opacity(0.4))
                HStack {
                    Text("Cuenta de MercadoPago")
                        .font(.system(size: 12))
                        .foregroundColor(.fnSlate)
                    Spacer()
                    Text(id)
                        .font(.system(size: 12, weight: .semibold, design: .monospaced))
                        .foregroundColor(.fnWhite)
                }
                if vm.status.liveMode == false {
                    Text("Cuenta de prueba: los cobros no son reales.")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(.fnAmber)
                }
            }

            if vm.status.status == "expired" {
                Text("La autorización venció. Reconectá tu cuenta para volver a cobrar directo.")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.fnAmber)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(18)
        .background(Color.fnSurface, in: RoundedRectangle(cornerRadius: 18))
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke((vm.status.connected ? Color.fnGreen : Color.fnAmber).opacity(0.35), lineWidth: 1)
        )
    }

    // MARK: - Comparativa

    private var howItWorks: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("La diferencia")
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(.fnSlate)
                .textCase(.uppercase)
                .tracking(0.5)

            comparisonRow(
                icon: "bolt.fill",
                color: .fnGreen,
                title: "Con tu cuenta conectada",
                lines: [
                    "El pago entra directo a tu MercadoPago",
                    "La comisión de FitNow se descuenta sola",
                    "No tenés que pedir nada ni esperar liquidación",
                ]
            )

            comparisonRow(
                icon: "clock.fill",
                color: .fnAmber,
                title: "Sin conectar",
                lines: [
                    "El pago lo cobra FitNow y te queda como saldo",
                    "Pedís el retiro con tu CBU o alias",
                    "Un administrador hace la transferencia a mano",
                ]
            )
        }
        .padding(18)
        .background(Color.fnSurface, in: RoundedRectangle(cornerRadius: 18))
    }

    private func comparisonRow(icon: String, color: Color, title: String, lines: [String]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(color)
                Text(title)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(.fnWhite)
            }
            ForEach(lines, id: \.self) { line in
                HStack(alignment: .top, spacing: 8) {
                    Circle().fill(color.opacity(0.6)).frame(width: 4, height: 4).padding(.top, 6)
                    Text(line)
                        .font(.system(size: 13))
                        .foregroundColor(.fnSlate)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    // MARK: - Acciones

    @ViewBuilder
    private var actions: some View {
        if !vm.status.available {
            Text("El cobro directo todavía no está habilitado en FitNow. Por ahora tus cobros se acreditan como saldo y los retirás por CBU.")
                .font(.system(size: 13))
                .foregroundColor(.fnSlate)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 12)
        } else if vm.status.connected {
            Button {
                showDisconnectConfirm = true
            } label: {
                Text("Desconectar MercadoPago")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.fnCrimson)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(Color.fnCrimson.opacity(0.10), in: RoundedRectangle(cornerRadius: 14))
            }
            .buttonStyle(ScaleButtonStyle())
            .disabled(vm.working)
        } else {
            FitNowButton(
                title: vm.status.status == "expired" ? "Reconectar MercadoPago" : "Conectar MercadoPago",
                icon: "link",
                gradient: FNGradient.success,
                isLoading: vm.working
            ) {
                Task { authorization = (await vm.authorizationURL()).map(AuthorizationTarget.init) }
            }

            Text("Te vamos a llevar a MercadoPago para que autorices el cobro. No vemos ni guardamos tus claves.")
                .font(.system(size: 11))
                .foregroundColor(.fnAsh)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 20)
        }
    }
}

// MARK: - Safari

/// El OAuth tiene que abrirse en un navegador de verdad: MercadoPago no permite
/// que la autorización pase por una WebView embebida.
private struct SafariView: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> SFSafariViewController {
        SFSafariViewController(url: url)
    }
    func updateUIViewController(_ controller: SFSafariViewController, context: Context) {}
}

/// Envoltorio para presentar la hoja: `URL` no es Identifiable de por sí.
private struct AuthorizationTarget: Identifiable {
    let url: URL
    var id: String { url.absoluteString }
}

extension Notification.Name {
    /// La cuenta de cobro cambió (volvimos del OAuth de MercadoPago).
    static let payoutAccountChanged = Notification.Name("FitNow.payoutAccountChanged")
}
