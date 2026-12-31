import Foundation
import SwiftData

/// Bloque explorado de ≈ 1,9 km.
@Model
final class ExploredCell {
    @Attribute(.unique) var key: Int
    var mask: Data

    init(key: Int, mask: Data) {
        self.key = key
        self.mask = mask
    }
}
