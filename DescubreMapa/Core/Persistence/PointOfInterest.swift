import Foundation
import SwiftData

/// Destino elegido para una salida.
@Model
final class PointOfInterest {
    @Attribute(.unique) var key: String     // nombre + subcelda
    var name: String
    var category: String?
    var latitude: Double
    var longitude: Double
    @Relationship(deleteRule: .nullify, inverse: \RouteRecord.destination) var routes: [RouteRecord] = []

    init(key: String, name: String, category: String?, latitude: Double, longitude: Double) {
        self.key = key
        self.name = name
        self.category = category
        self.latitude = latitude
        self.longitude = longitude
    }
}
