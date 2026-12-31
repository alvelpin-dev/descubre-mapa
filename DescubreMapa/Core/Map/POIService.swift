import MapKit

enum POIFilter: String, CaseIterable, Identifiable {
    case nature, culture, food

    var id: Self { self }

    var title: String {
        switch self {
        case .nature: "Naturaleza"
        case .culture: "Cultura"
        case .food: "Comer y beber"
        }
    }

    var symbol: String {
        switch self {
        case .nature: "leaf.fill"
        case .culture: "building.columns.fill"
        case .food: "fork.knife"
        }
    }

    fileprivate var categories: [MKPointOfInterestCategory] {
        switch self {
        case .nature: [.park, .nationalPark, .beach]
        case .culture: [.museum]
        case .food: [.cafe, .bakery, .restaurant]
        }
    }

    /// Sin categoría propia en iOS 17: se buscan por texto.
    fileprivate var queries: [String] {
        switch self {
        case .nature: ["Mirador"]
        case .culture: ["Castillo", "Monumento"]
        case .food: []
        }
    }
}

struct Place: Identifiable, Equatable {
    let id: String
    let name: String
    let kind: String
    let filter: POIFilter
    let latitude: Double
    let longitude: Double

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    init(name: String, kind: String, filter: POIFilter, coordinate: CLLocationCoordinate2D) {
        let point = MKMapPoint(coordinate)
        let size = Double(ExploredGrid.cellSize)
        id = "\(name)|\(Int(point.x / size))|\(Int(point.y / size))"
        self.name = name
        self.kind = kind
        self.filter = filter
        latitude = coordinate.latitude
        longitude = coordinate.longitude
    }

    static func unexploredArea(at coordinate: CLLocationCoordinate2D) -> Place {
        Place(name: "Zona sin explorar", kind: "Sin sitio de interés conocido", filter: .nature, coordinate: coordinate)
    }
}

@MainActor
enum POIService {
    /// Como mucho 3 peticiones, una detrás de otra, para no agotar el límite de Apple.
    static func search(_ filter: POIFilter, in region: MKCoordinateRegion) async throws -> [Place] {
        let request = MKLocalPointsOfInterestRequest(coordinateRegion: region)
        request.pointOfInterestFilter = MKPointOfInterestFilter(including: filter.categories)
        var searches: [(search: MKLocalSearch, kind: String?)] = [(MKLocalSearch(request: request), nil)]

        for query in filter.queries {
            let request = MKLocalSearch.Request()
            request.naturalLanguageQuery = query
            request.region = region
            request.resultTypes = .pointOfInterest
            // Evita el «Bar El Castillo» o la «Calle Mirador» con hotel.
            request.pointOfInterestFilter = MKPointOfInterestFilter(excluding: unrelated)
            searches.append((MKLocalSearch(request: request), query))
        }

        let area = mapRect(of: region)
        var places: [String: Place] = [:]
        var failure: Error?
        for (search, kind) in searches {
            try Task.checkCancellation()
            do {
                for item in try await search.start().mapItems {
                    guard let place = place(from: item, kind: kind, filter: filter),
                          area.contains(MKMapPoint(place.coordinate)),
                          places[place.id] == nil else { continue }
                    places[place.id] = place
                }
            } catch let error as MKError where error.code == .placemarkNotFound {
                continue // sin resultados
            } catch {
                failure = error
            }
        }
        if places.isEmpty, let failure { throw failure }
        return Array(places.values)
    }

    /// Naturaleza y cultura cerca de un punto, con una sola petición.
    static func destinations(near center: CLLocationCoordinate2D, radius: CLLocationDistance) async throws -> [Place] {
        let request = MKLocalPointsOfInterestRequest(center: center, radius: radius)
        let nature = POIFilter.nature.categories
        request.pointOfInterestFilter = MKPointOfInterestFilter(including: nature + POIFilter.culture.categories)
        do {
            return try await MKLocalSearch(request: request).start().mapItems.compactMap { item in
                let isNature = item.pointOfInterestCategory.map(nature.contains) ?? false
                return place(from: item, kind: nil, filter: isNature ? .nature : .culture)
            }
        } catch let error as MKError where error.code == .placemarkNotFound {
            return []
        }
    }

    private static let unrelated: [MKPointOfInterestCategory] = [
        .restaurant, .cafe, .bakery, .brewery, .winery, .nightlife, .hotel, .store, .foodMarket,
        .school, .university, .parking, .publicTransport, .gasStation, .evCharger, .bank, .atm,
        .pharmacy, .hospital, .fitnessCenter, .laundry, .carRental, .postOffice, .police,
    ]

    private static func place(from item: MKMapItem, kind: String?, filter: POIFilter) -> Place? {
        guard let name = item.name else { return nil }
        return Place(name: name, kind: kind ?? title(of: item.pointOfInterestCategory),
                     filter: filter, coordinate: item.placemark.coordinate)
    }

    private static func title(of category: MKPointOfInterestCategory?) -> String {
        switch category {
        case .some(.park): "Parque"
        case .some(.nationalPark): "Parque nacional"
        case .some(.beach): "Playa"
        case .some(.museum): "Museo"
        case .some(.cafe): "Cafetería"
        case .some(.bakery): "Panadería"
        case .some(.restaurant): "Restaurante"
        default: "Sitio de interés"
        }
    }

    private static func mapRect(of region: MKCoordinateRegion) -> MKMapRect {
        let center = region.center, span = region.span
        let topLeft = MKMapPoint(CLLocationCoordinate2D(latitude: center.latitude + span.latitudeDelta / 2,
                                                        longitude: center.longitude - span.longitudeDelta / 2))
        let bottomRight = MKMapPoint(CLLocationCoordinate2D(latitude: center.latitude - span.latitudeDelta / 2,
                                                            longitude: center.longitude + span.longitudeDelta / 2))
        return MKMapRect(x: topLeft.x, y: topLeft.y,
                         width: bottomRight.x - topLeft.x, height: bottomRight.y - topLeft.y)
    }
}
