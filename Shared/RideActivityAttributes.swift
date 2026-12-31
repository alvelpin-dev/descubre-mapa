import ActivityKit
import Foundation

/// Datos que la app envía a la Dynamic Island y a la pantalla bloqueada.
struct RideActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var distance = 0.0      // metros
        var speed = 0.0         // km/h
    }

    let startedAt: Date
    let destination: String?
    let plannedDistance: Double?    // metros, ida y vuelta
}
