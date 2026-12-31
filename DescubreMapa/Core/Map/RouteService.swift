import MapKit

struct RouteSuggestion: Identifiable {
    let place: Place
    let polyline: MKPolyline
    let roundTrip: Double       // metros
    let newFraction: Double     // 0...1
    let isWalking: Bool
    let speed: Double           // km/h con que se planificó

    var id: String { place.id }

    /// «10 km ida · 20 km total · ~60 min»
    var summary: String {
        let format = FloatingPointFormatStyle<Double>.number.precision(.fractionLength(0...1))
        let minutes = Int((roundTrip / 1000 / speed * 60).rounded())
        return "\((roundTrip / 2000).formatted(format)) km ida · \((roundTrip / 1000).formatted(format)) km total · ~\(minutes) min"
    }
}

@MainActor
enum RouteService {
    private static let maxRequests = 24

    /// Hasta 3 destinos, uno por rumbo, ordenados por ruta nueva.
    static func suggest(from origin: CLLocationCoordinate2D, roundTrip: Double, speed: Double,
                        grid: ExploredGrid) async throws -> [RouteSuggestion] {
        let center = MKMapPoint(origin)
        let scale = MKMapPointsPerMeterAtLatitude(origin.latitude)
        let bearings = DestinationPlanner.bearings(
            in: grid, x: center.x, y: center.y,
            radius: DestinationPlanner.radius(roundTrip: roundTrip, detours: []) * scale,
            offset: .random(in: 0..<(.pi / 6)))

        var found: [RouteSuggestion] = []
        var detours: [Double] = []
        var requests = 0
        var transport = MKDirectionsTransportType.cycling
        var cyclingWorks = false
        var failures = 0
        var lastFailure: Error?

        for bearing in bearings where found.count < 3 && requests + 2 <= maxRequests {
            try Task.checkCancellation()
            let radius = DestinationPlanner.radius(roundTrip: roundTrip, detours: detours)
            let end = DestinationPlanner.point(x: center.x, y: center.y, bearing: bearing, distance: radius * scale)
            let target = MKMapPoint(x: end.x, y: end.y)
            do {
                requests += 1
                let sites = try await POIService.destinations(near: target.coordinate,
                                                              radius: min(3000, max(300, radius * 0.15)))
                let site = sites
                    .filter { place in
                        let point = MKMapPoint(place.coordinate)
                        return !grid.isExplored(nearX: point.x, y: point.y)
                            && !found.contains { $0.id == place.id }
                            && offBy(place, radius, center) <= radius * 0.15
                    }
                    .min { offBy($0, radius, center) < offBy($1, radius, center) }
                if site == nil, grid.isExplored(nearX: target.x, y: target.y) { continue }
                let destination = site?.coordinate ?? target.coordinate

                try Task.checkCancellation()
                requests += 1
                var routes = try await calculate(from: origin, to: destination, by: transport)
                var isWalking = transport == .walking
                if !isWalking {
                    // `transportType` no sirve: Apple etiqueta como `.automobile` también las ciclistas.
                    let received = routes.count
                    routes.removeAll {
                        DestinationPlanner.isCarRoute(meters: $0.distance, seconds: $0.expectedTravelTime,
                                                      hasHighways: $0.hasHighways)
                    }
                    let gotCar = routes.count < received
                    if !routes.isEmpty {
                        cyclingWorks = true
                    } else if gotCar || !cyclingWorks, requests < maxRequests {
                        // Sin cobertura ciclista en la zona, el resto se pide ya a pie.
                        if gotCar, !cyclingWorks { transport = .walking }
                        requests += 1
                        isWalking = true
                        routes = try await calculate(from: origin, to: destination, by: .walking)
                    }
                }

                if let shortest = routes.map(\.distance).min() {
                    detours.append(shortest / max(1, center.distance(to: MKMapPoint(destination))))
                }
                let best = routes
                    .filter { DestinationPlanner.fits(oneWay: $0.distance, roundTrip: roundTrip) }
                    .map { (route: $0, new: newFraction(of: $0.polyline, in: grid)) }
                    .max { $0.new < $1.new }
                guard let best else { continue }
                // Sin sitio, el destino es donde acaba el camino, no el punto teórico.
                let last = best.route.polyline.points()[best.route.polyline.pointCount - 1]
                found.append(RouteSuggestion(place: site ?? .unexploredArea(at: last.coordinate),
                                             polyline: best.route.polyline,
                                             roundTrip: best.route.distance * 2,
                                             newFraction: best.new,
                                             isWalking: isWalking,
                                             speed: speed))
            } catch {
                // Un fallo suelto se tolera; dos, o el límite de Apple, no.
                lastFailure = error
                failures += 1
                if failures == 2 || (error as? MKError)?.code == .loadingThrottled { break }
            }
        }
        if found.isEmpty, let lastFailure { throw lastFailure }
        return found.sorted { $0.newFraction > $1.newFraction }
    }

    private static func offBy(_ place: Place, _ radius: Double, _ center: MKMapPoint) -> Double {
        abs(center.distance(to: MKMapPoint(place.coordinate)) - radius)
    }

    private static func newFraction(of polyline: MKPolyline, in grid: ExploredGrid) -> Double {
        let points = UnsafeBufferPointer(start: polyline.points(), count: polyline.pointCount)
        return DestinationPlanner.newFraction(of: points.map { (x: $0.x, y: $0.y) }, in: grid)
    }

    private static func calculate(from origin: CLLocationCoordinate2D, to destination: CLLocationCoordinate2D,
                                  by transport: MKDirectionsTransportType) async throws -> [MKRoute] {
        let request = MKDirections.Request()
        request.source = MKMapItem(placemark: MKPlacemark(coordinate: origin))
        request.destination = MKMapItem(placemark: MKPlacemark(coordinate: destination))
        request.transportType = transport
        request.requestsAlternateRoutes = true
        do {
            return try await MKDirections(request: request).calculate().routes.filter { $0.polyline.pointCount > 1 }
        } catch let error as MKError where error.code == .directionsNotFound || error.code == .placemarkNotFound {
            return [] // sin camino: mar, montaña…
        }
    }
}
