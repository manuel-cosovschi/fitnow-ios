// RunSessionTracker.swift
// Tracks an active running session: starts a server-side session, flushes
// GPS telemetry in batches, and finalises/abandons on request.
import Foundation
import CoreLocation
import Combine

// Decodable wrapper for the session object returned by POST /run/sessions
private struct RunSessionCreated: Decodable { let id: Int }

// POST /run/sessions/:id/points → { saved: N, limit: {...} }
private struct TelemetrySaved: Decodable {
    let saved: Int
    let limit: RunPlanLimit?
}

/// Estado del tope de distancia del plan, tal como lo informa el backend en
/// cada push de telemetría y al cerrar la corrida.
struct RunPlanLimit: Decodable {
    let plan: String
    let maxDistanceM: Int?
    let distanceM: Int?
    let remainingM: Int?
    let reached: Bool

    enum CodingKeys: String, CodingKey {
        case plan, reached
        case maxDistanceM = "max_distance_m"
        case distanceM    = "distance_m"
        case remainingM   = "remaining_m"
    }
}

@MainActor
final class RunSessionTracker: ObservableObject {

    // MARK: - Published state
    @Published private(set) var sessionId: Int?
    @Published private(set) var totalDistanceM: CLLocationDistance = 0
    /// Ritmo actual en segundos por kilómetro, medido sobre los últimos tramos
    /// de movimiento real. nil = todavía no hay tramo suficiente para calcularlo.
    @Published private(set) var currentPaceSecPerKm: Double?
    /// Momento de la última lectura de GPS aceptada. Sirve para saber si el
    /// ritmo que se está mostrando sigue vigente o quedó viejo porque parqueaste.
    @Published private(set) var lastPointAt: Date?
    /// Post-run AI analysis, fetched after the run is finalised.
    @Published private(set) var analysis: RunAnalysis?
    @Published private(set) var analyzing = false
    /// El análisis con IA es de FitNow+: en el plan gratis se ofrece el upgrade
    /// en vez de un error.
    @Published private(set) var analysisLocked = false
    /// Tope de distancia del plan (nil = sin tope) y si ya se alcanzó. Lo manda
    /// el backend con cada lote de telemetría: es él quien lleva la cuenta.
    @Published private(set) var planLimitM: Int?
    @Published private(set) var planLimitReached = false

    // MARK: - Private state
    private var pendingPoints: [[String: Any]] = []
    private var bag = Set<AnyCancellable>()
    private var startedAt: Date?
    private var lastLocation: CLLocation?
    // Guardados de start(): permiten recrear la sesión al finalizar si el POST
    // inicial falló (p. ej. la base estaba caída), así el análisis igual funciona.
    private var startRouteId: Int?
    private var startOriginLat: Double = 0
    private var startOriginLng: Double = 0
    /// Ventana de muestras (instante, distancia acumulada) de los últimos
    /// `paceWindowSeconds` para calcular el ritmo actual.
    private var paceWindow: [(t: Date, d: CLLocationDistance)] = []
    /// Un minuto: suficiente para promediar el ruido del GPS y corto como para
    /// que el número siga el cambio real cuando pasás de caminar a trotar.
    private let paceWindowSeconds: TimeInterval = 60
    /// Mínimos para que el ritmo signifique algo: con menos tiempo o menos
    /// metros el cociente lo domina el error del GPS.
    private let paceMinSeconds: TimeInterval = 15
    private let paceMinMeters: CLLocationDistance = 40

    /// Flush when this many points have accumulated
    private let flushThreshold = 10

    // MARK: - API

    /// Call once when navigation begins. `routeId` is nil when a generated
    /// route has no DB id (e.g. client-side AI routes).
    func start(routeId: Int?, originLat: Double, originLng: Double) {
        guard sessionId == nil else { return }
        startedAt = Date()
        totalDistanceM = 0
        lastLocation = nil
        paceWindow = []
        currentPaceSecPerKm = nil
        lastPointAt = nil
        startRouteId   = routeId
        startOriginLat = originLat
        startOriginLng = originLng
        planLimitReached = false
        planLimitM = EntitlementsService.shared.runLimitMeters

        var body: [String: Any] = [
            "origin_lat": originLat,
            "origin_lng": originLng,
        ]
        if let rid = routeId { body["route_id"] = rid }

        guard let data = try? JSONSerialization.data(withJSONObject: body) else { return }

        APIClient.shared.requestPublisher("run/sessions",
                                 method: "POST",
                                 body: data,
                                 authorized: true)
            .sink(
                receiveCompletion: { _ in },
                receiveValue: { [weak self] (resp: RunSessionCreated) in
                    self?.sessionId = resp.id
                }
            )
            .store(in: &bag)
    }

    /// Call on every GPS update from the location manager.
    func addPoint(_ location: CLLocation) {
        // Filtro anti-ruido de GPS: parado en un escritorio el GPS "salta" unos
        // metros entre lecturas, y sin filtrar eso se sumaría como distancia real.
        // 1) Descartamos lecturas imprecisas (adentro la precisión empeora).
        guard location.horizontalAccuracy > 0, location.horizontalAccuracy <= 20 else { return }

        // 2) El chip del GPS reporta la velocidad real (por efecto Doppler):
        //    parado da ~0, así que exigimos velocidad de caminata o más.
        //    (< 0 significa "desconocida": en ese caso no bloqueamos por esto.)
        guard location.speed < 0 || location.speed >= 0.7 else { return }

        if let prev = lastLocation {
            let step = location.distance(from: prev)
            let dt   = location.timestamp.timeIntervalSince(prev.timestamp)
            guard dt > 0 else { return }
            // 3) El paso tiene que ser coherente: más grande que la propia
            //    incertidumbre del GPS (un salto menor que tu margen de error es
            //    ruido, no movimiento), de al menos 8 m, y con una velocidad de
            //    persona (ni "teletransporte" ni drift lento acumulado).
            let speed = step / dt
            guard step >= 8, step > location.horizontalAccuracy, speed >= 0.7, speed <= 12 else { return }
            totalDistanceM += step
        }
        lastLocation = location
        updatePace(at: location.timestamp)

        var point: [String: Any] = [
            "ts_ms": Int(location.timestamp.timeIntervalSince1970 * 1000),
            "lat":   location.coordinate.latitude,
            "lng":   location.coordinate.longitude,
        ]
        if location.altitude != 0      { point["elevation_m"] = location.altitude }
        if location.speed > 0          { point["speed_mps"]   = location.speed    }
        if location.horizontalAccuracy > 0 { point["accuracy_m"] = location.horizontalAccuracy }

        pendingPoints.append(point)

        // El backend es el que manda, pero esperar al próximo lote dejaría
        // correr 100 m de más: en cuanto la cuenta local toca el tope se corta
        // y se sube lo pendiente para que el servidor cierre la misma distancia.
        if let limit = planLimitM, totalDistanceM >= Double(limit) {
            planLimitReached = true
            flush()
            return
        }

        if pendingPoints.count >= flushThreshold { flush() }
    }

    /// Ritmo sobre la ventana móvil, no sobre toda la sesión. El promedio desde
    /// el arranque arrastra el rato que estuviste parado antes de empezar a
    /// correr, y hasta bien entrada la salida muestra un ritmo que no es el tuyo.
    private func updatePace(at now: Date) {
        lastPointAt = now
        paceWindow.append((now, totalDistanceM))
        let cutoff = now.addingTimeInterval(-paceWindowSeconds)
        paceWindow.removeAll { $0.t < cutoff }

        guard let first = paceWindow.first, let last = paceWindow.last else {
            currentPaceSecPerKm = nil
            return
        }
        let seconds = last.t.timeIntervalSince(first.t)
        let meters  = last.d - first.d
        guard seconds >= paceMinSeconds, meters >= paceMinMeters else { return }
        currentPaceSecPerKm = seconds / (meters / 1000.0)
    }

    /// Push accumulated points to the server. Safe to call with 0 points.
    func flush() {
        guard let sid = sessionId, !pendingPoints.isEmpty else { return }
        let batch = pendingPoints
        pendingPoints = []

        guard let data = try? JSONSerialization.data(withJSONObject: ["points": batch]) else { return }

        APIClient.shared.requestPublisher("run/sessions/\(sid)/points",
                                 method: "POST",
                                 body: data,
                                 authorized: true)
            .sink(
                receiveCompletion: { _ in },
                receiveValue: { [weak self] (resp: TelemetrySaved) in
                    self?.applyLimit(resp.limit)
                }
            )
            .store(in: &bag)
    }

    /// Adopta el tope que informa el backend. Cuando se alcanza, la vista de
    /// navegación corta la corrida y ofrece FitNow+.
    private func applyLimit(_ limit: RunPlanLimit?) {
        guard let limit else { return }
        planLimitM = limit.maxDistanceM
        if limit.reached { planLimitReached = true }
    }

    /// Call when the user completes the run.
    func finish() {
        flush()
        let distanceM = totalDistanceM
        let started   = startedAt
        let end        = Date()
        analysis = nil
        analysisLocked = false
        analyzing = true

        Task { @MainActor in
            // Si la sesión no se creó en el backend (falló el POST inicial), la
            // creamos ahora, así igual podemos finalizar y pedir el análisis.
            guard let sid = await self.ensureSession() else { self.analyzing = false; return }
            self.sessionId = nil

            // Pulso promedio de la ventana de la corrida desde HealthKit (Apple
            // Watch), para que el análisis del coach use el esfuerzo real.
            var avgHR: Double? = nil
            if let s = started {
                avgHR = await HealthKitService.shared.averageHeartRate(from: s, to: end)
            }
            self.postFinish(sid: sid, distanceM: distanceM, started: started, end: end, avgHR: avgHR)
        }
    }

    /// Devuelve la sesión activa o intenta crearla ahora si el POST inicial falló.
    private func ensureSession() async -> Int? {
        if let sid = sessionId { return sid }
        var body: [String: Any] = ["origin_lat": startOriginLat, "origin_lng": startOriginLng]
        if let rid = startRouteId { body["route_id"] = rid }
        guard let data = try? JSONSerialization.data(withJSONObject: body) else { return nil }
        let created: RunSessionCreated? = try? await APIClient.shared.request(
            "run/sessions", method: "POST", body: data, authorized: true)
        if let id = created?.id { sessionId = id; return id }
        return nil
    }

    private func postFinish(sid: Int, distanceM: CLLocationDistance, started: Date?, end: Date, avgHR: Double?) {
        var body: [String: Any] = ["distance_m": Int(distanceM)]
        if let s = started { body["duration_s"] = Int(end.timeIntervalSince(s)) }
        if let hr = avgHR, hr > 0 { body["avg_hr_bpm"] = Int(hr.rounded()) }

        guard let data = try? JSONSerialization.data(withJSONObject: body) else { analyzing = false; return }

        APIClient.shared.requestPublisher("run/sessions/\(sid)/finish",
                                 method: "POST",
                                 body: data,
                                 authorized: true)
            .sink(
                receiveCompletion: { [weak self] completion in
                    if case .failure = completion { self?.analyzing = false }
                },
                receiveValue: { [weak self] (_: SimpleOK) in
                    self?.fetchAnalysis(sessionId: sid)
                }
            )
            .store(in: &bag)

        // Save the workout to HealthKit
        if let s = started {
            Task {
                await HealthKitService.shared.saveRun(
                    distanceMeters: distanceM,
                    durationSeconds: end.timeIntervalSince(s),
                    startDate: s,
                    endDate: end
                )
            }
        }
    }

    /// After the run is finalised, ask the backend for the grounded AI analysis.
    private func fetchAnalysis(sessionId sid: Int) {
        guard let data = try? JSONSerialization.data(withJSONObject: ["session_id": sid]) else {
            analyzing = false
            return
        }
        APIClient.shared.requestPublisher("ai/run-analysis",
                                 method: "POST",
                                 body: data,
                                 authorized: true)
            .sink(
                receiveCompletion: { [weak self] completion in
                    if case .failure(let error) = completion,
                       let api = error as? APIError, api.isPremiumRequired {
                        self?.analysisLocked = true
                    }
                    self?.analyzing = false
                },
                receiveValue: { [weak self] (a: RunAnalysis) in
                    self?.analysis = a
                    self?.analyzing = false
                }
            )
            .store(in: &bag)
    }

    /// Call when the user exits navigation without completing the run.
    func abandon() {
        pendingPoints = []
        guard let sid = sessionId else { return }
        sessionId = nil

        APIClient.shared.requestPublisher("run/sessions/\(sid)/abandon",
                                 method: "POST",
                                 authorized: true)
            .sink(
                receiveCompletion: { _ in },
                receiveValue: { (_: SimpleOK) in }
            )
            .store(in: &bag)
    }
}
