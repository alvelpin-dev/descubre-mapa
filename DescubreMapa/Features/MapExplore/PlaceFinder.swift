import MapKit
import Observation

/// Estado de la búsqueda de sitios en la zona visible.
@MainActor
@Observable
final class PlaceFinder {
    var filter = POIFilter.nature
    var selected: Place?
    private(set) var places: [Place] = []
    private(set) var isSearching = false
    private(set) var message: String?

    /// La actualiza el mapa al moverse; no se observa para no redibujar la pantalla.
    @ObservationIgnored var region: MKCoordinateRegion?
    @ObservationIgnored private var task: Task<Void, Never>?

    func filterChanged() {
        places = []
        search()
    }

    func search() {
        task?.cancel()
        isSearching = false
        guard let region, region.span.latitudeDelta < 0.5, region.span.longitudeDelta < 0.5 else {
            message = "Acerca el mapa para buscar sitios."
            return
        }
        isSearching = true
        message = nil
        let filter = filter
        task = Task {
            var found: [Place] = []
            var problem: String?
            do {
                found = try await POIService.search(filter, in: region)
                if found.isEmpty { problem = "No hay sitios de «\(filter.title)» en esta zona." }
            } catch let error as MKError where error.code == .loadingThrottled {
                problem = "Demasiadas búsquedas seguidas. Espera un minuto."
            } catch {
                problem = "No se pudo buscar. Comprueba tu conexión."
            }
            // Si se lanzó otra búsqueda, manda la nueva.
            guard !Task.isCancelled else { return }
            places = found
            message = problem
            isSearching = false
        }
    }
}
