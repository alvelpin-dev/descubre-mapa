// Cuadrícula de zonas exploradas. Solo Foundation: se comprueba en CI sin simulador.
import Foundation

/// Máscara de un bloque: 64 filas de 64 bits. Un bit a 1 = subcelda descubierta.
struct BlockMask: Equatable {
    struct Run: Equatable {
        let x: Int
        let y: Int
        let length: Int
    }

    var rows = [UInt64](repeating: 0, count: 64)

    init() {}

    init?(data: Data) {
        guard data.count == 512 else { return nil }
        data.withUnsafeBytes { raw in
            rows = (0..<64).map { UInt64(littleEndian: raw.loadUnaligned(fromByteOffset: $0 * 8, as: UInt64.self)) }
        }
    }

    var data: Data {
        rows.map(\.littleEndian).withUnsafeBufferPointer { Data(buffer: $0) }
    }

    /// Tramos horizontales a dibujar. `factor` (1, 8 o 64) agrupa subceldas al alejar el zoom.
    func runs(factor: Int) -> [Run] {
        var result: [Run] = []
        let side = 64 / factor
        for y in 0..<side {
            var bits: UInt64 = 0
            for row in (y * factor)..<((y + 1) * factor) { bits |= rows[row] }
            if factor > 1 {
                let group: UInt64 = factor == 64 ? .max : (1 << factor) - 1
                var coarse: UInt64 = 0
                for x in 0..<side where bits & (group << (x * factor)) != 0 { coarse |= 1 << x }
                bits = coarse
            }
            while bits != 0 {
                let start = bits.trailingZeroBitCount
                let length = (~(bits >> start)).trailingZeroBitCount
                result.append(Run(x: start, y: y, length: length))
                bits = start + length >= 64 ? 0 : bits & (.max << (start + length))
            }
        }
        return result
    }
}

/// Las coordenadas son puntos de `MKMapPoint` (mundo de 2^28 de lado).
struct ExploredGrid {
    static let cellSize = 256                 // ≈ 29 m a 40° de latitud
    static let blockSize = cellSize * 64      // ≈ 1,9 km
    private static let cellCount = (1 << 28) / cellSize

    private(set) var blocks: [Int: BlockMask] = [:]

    mutating func insert(_ mask: BlockMask, forKey key: Int) {
        blocks[key] = mask
    }

    /// Marca la subcelda del punto y sus 8 vecinas. Devuelve los bloques que han cambiado.
    @discardableResult
    mutating func mark(x: Double, y: Double) -> Set<Int> {
        let cellX = Int(x) / Self.cellSize
        let cellY = Int(y) / Self.cellSize
        var changed: Set<Int> = []
        for dy in -1...1 {
            for dx in -1...1 {
                if let key = set(cellX + dx, cellY + dy) { changed.insert(key) }
            }
        }
        return changed
    }

    func contains(cellX: Int, cellY: Int) -> Bool {
        guard let mask = blocks[Self.key(cellX, cellY)] else { return false }
        return mask.rows[cellY & 63] & (1 << (cellX & 63)) != 0
    }

    /// Hay algo explorado a 3 subceldas o menos (≈ 100 m) del punto.
    func isExplored(nearX x: Double, y: Double) -> Bool {
        let cellX = Int(x) / Self.cellSize
        let cellY = Int(y) / Self.cellSize
        return (-3...3).contains { dy in
            (-3...3).contains { dx in contains(cellX: cellX + dx, cellY: cellY + dy) }
        }
    }

    /// Esquina superior izquierda del bloque, en puntos de mapa.
    static func origin(ofBlock key: Int) -> (x: Double, y: Double) {
        (Double((key >> 14) * blockSize), Double((key & 0x3FFF) * blockSize))
    }

    static func blockKey(x: Int, y: Int) -> Int {
        (x << 14) | y
    }

    private static func key(_ cellX: Int, _ cellY: Int) -> Int {
        blockKey(x: cellX >> 6, y: cellY >> 6)
    }

    private mutating func set(_ cellX: Int, _ cellY: Int) -> Int? {
        guard (0..<Self.cellCount).contains(cellX), (0..<Self.cellCount).contains(cellY) else { return nil }
        let key = Self.key(cellX, cellY)
        let bit: UInt64 = 1 << (cellX & 63)
        if (blocks[key]?.rows[cellY & 63] ?? 0) & bit != 0 { return nil }
        blocks[key, default: BlockMask()].rows[cellY & 63] |= bit
        return key
    }

    /// Salidas inventadas de 40 km desde un punto, solo para medir la fluidez.
    static func synthetic(km: Double, centerX: Double, centerY: Double, pointsPerMeter: Double) -> ExploredGrid {
        var grid = ExploredGrid()
        let step = 15 * pointsPerMeter
        var done = 0.0
        while done < km {
            var x = centerX
            var y = centerY
            var heading = Double.random(in: 0..<(2 * .pi))
            for index in 0..<(40_000 / 15) {
                if index % 17 == 0 { heading += Double.random(in: -0.8...0.8) }
                x += cos(heading) * step
                y += sin(heading) * step
                grid.mark(x: x, y: y)
            }
            done += 40
        }
        return grid
    }
}
