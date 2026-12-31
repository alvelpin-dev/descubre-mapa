import Foundation
import SwiftData

/// Una salida grabada.
@Model
final class RouteRecord {
    var startedAt: Date
    var endedAt: Date?                 // nil = en curso o interrumpida
    var distance: Double = 0           // metros
    var movingTime: TimeInterval = 0
    /// 12 bytes por punto: latitud y longitud (Float32) y segundo desde el inicio (UInt32).
    @Attribute(.externalStorage) var track: Data = Data()

    var destination: PointOfInterest?

    init(startedAt: Date) {
        self.startedAt = startedAt
    }
}
