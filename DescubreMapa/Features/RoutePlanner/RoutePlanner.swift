import MapKit
import Observation

/// Estado del planificador: lo pedido, las sugerencias y la ruta elegida.
@MainActor
@Observable
final class RoutePlanner {
    enum Unit: String, CaseIterable, Identifiable {
        case kilometers = "Kilómetros"
        case minutes = "Minutos"

        var id: Self { self }
    }

    enum Pace: String, CaseIterable, Identifiable {
        case own = "Mi media"
        case easy = "Paseo"
        case normal = "Normal"
        case fast = "Rápido"

        var id: Self { self }
    }

    var unit = Unit.kilometers
    var kilometers = 30.0
    var minutes = 90.0
    var pace = Pace.normal
    var selected: RouteSuggestion?
    private(set) var ownSpeed: Double?     // km/h; nil sin historial
    private(set) var suggestions: [RouteSuggestion] = []
    private(set) var isPlanning = false
    private(set) var message: String?

    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private var hasLoadedPace = false

    /// Sin historial no se ofrece «Mi media».
    var paces: [Pace] { ownSpeed == nil ? [.easy, .normal, .fast] : Pace.allCases }

    var speed: Double {     // km/h
        switch pace {
        case .own: ownSpeed ?? 20
        case .easy: 15
        case .normal: 20
        case .fast: 25
        }
    }

    /// Metros en total, ida y vuelta.
    var roundTrip: Double {
        unit == .kilometers ? kilometers * 1000 : DestinationPlanner.roundTrip(minutes: minutes, speed: speed)
    }

    /// La primera vez propone la media real; después respeta lo que se haya elegido.
    func loadPace(from session: RideSession) {
        ownSpeed = session.averageSpeed()
        if !hasLoadedPace, ownSpeed != nil { pace = .own }
        if ownSpeed == nil, pace == .own { pace = .normal }
        hasLoadedPace = true
    }

    func plan(with session: RideSession) {
        cancel()
        suggestions = []
        message = nil
        guard !session.isDenied else {
            message = "Sin permiso de ubicación no puedo buscar rutas. Actívalo en Ajustes."
            return
        }
        isPlanning = true
        let meters = roundTrip
        let speed = speed
        task = Task {
            var found: [RouteSuggestion] = []
            var problem: String?
            if let origin = await session.currentLocation() {
                do {
                    found = try await RouteService.suggest(from: origin.coordinate, roundTrip: meters, speed: speed,
                                                           grid: session.store.realGrid)
                    if found.isEmpty {
                        problem = "No he encontrado rutas nuevas de esa distancia. Prueba con más."
                    } else if found.count < 3 {
                        problem = "No han salido 3 opciones. Con más distancia suele haber más."
                    }
                } catch let error as MKError where error.code == .loadingThrottled {
                    problem = "Demasiadas búsquedas seguidas. Espera un minuto."
                } catch {
                    problem = "No se pudieron calcular rutas. Comprueba tu conexión."
                }
            } else {
                problem = "No encuentro tu posición. Activa «Ubicación precisa» o sal a cielo abierto."
            }
            // Cancelado o sustituido por otra búsqueda.
            guard !Task.isCancelled else { return }
            suggestions = found
            message = problem
            isPlanning = false
        }
    }

    func cancel() {
        task?.cancel()
        isPlanning = false
    }
}
