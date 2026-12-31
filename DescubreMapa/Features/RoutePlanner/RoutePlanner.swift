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

    var unit = Unit.kilometers
    var kilometers = 30.0
    var minutes = 90.0
    var selected: RouteSuggestion?
    private(set) var suggestions: [RouteSuggestion] = []
    private(set) var speed = DestinationPlanner.defaultSpeed    // km/h
    private(set) var isPlanning = false
    private(set) var message: String?

    @ObservationIgnored private var task: Task<Void, Never>?

    func plan(with session: RideSession) {
        cancel()
        suggestions = []
        message = nil
        guard !session.isDenied else {
            message = "Sin permiso de ubicación no puedo buscar rutas. Actívalo en Ajustes."
            return
        }
        isPlanning = true
        speed = session.averageSpeed()
        let meters = (unit == .kilometers ? kilometers : minutes / 60 * speed) * 1000
        task = Task {
            var found: [RouteSuggestion] = []
            var problem: String?
            if let origin = await session.currentLocation() {
                do {
                    found = try await RouteService.suggest(from: origin.coordinate, roundTrip: meters,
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
