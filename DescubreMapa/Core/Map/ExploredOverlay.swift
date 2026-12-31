import MapKit

/// Cuadrícula en memoria, compartida entre el hilo principal y los hilos de dibujo.
final class ExploredStore: @unchecked Sendable {
    /// Bloques a redibujar (nil = todo). Se llama en el hilo principal.
    var onChange: (@MainActor (Set<Int>?) -> Void)?

    private let lock = NSLock()
    private var real = ExploredGrid()
    private var test: ExploredGrid?

    var visibleBlocks: [Int: BlockMask] {
        lock.withLock { (test ?? real).blocks }
    }

    /// Copia de lo explorado de verdad, para planificar.
    var realGrid: ExploredGrid {
        lock.withLock { real }
    }

    @MainActor func replace(with grid: ExploredGrid) {
        lock.withLock { real = grid }
        onChange?(nil)
    }

    @MainActor func showTest(_ grid: ExploredGrid?) {
        lock.withLock { test = grid }
        onChange?(nil)
    }

    @MainActor func mark(x: Double, y: Double) -> Set<Int> {
        let (changed, isVisible) = lock.withLock { (real.mark(x: x, y: y), test == nil) }
        if isVisible, !changed.isEmpty { onChange?(changed) }
        return changed
    }

    /// Siempre sobre lo real, aunque se estén viendo los datos de prueba.
    func isExplored(_ coordinate: CLLocationCoordinate2D) -> Bool {
        let point = MKMapPoint(coordinate)
        return lock.withLock { real.isExplored(nearX: point.x, y: point.y) }
    }

    func data(forBlock key: Int) -> Data? {
        lock.withLock { real.blocks[key]?.data }
    }
}

/// Un único overlay que cubre el mundo.
final class ExploredOverlay: NSObject, MKOverlay {
    let coordinate = CLLocationCoordinate2D(latitude: 0, longitude: 0)
    let boundingMapRect = MKMapRect.world
}

final class ExploredOverlayRenderer: MKOverlayRenderer {
    private let store: ExploredStore

    init(overlay: ExploredOverlay, store: ExploredStore) {
        self.store = store
        super.init(overlay: overlay)
    }

    // Se ejecuta en segundo plano y en varios hilos a la vez.
    override func draw(_ mapRect: MKMapRect, zoomScale: MKZoomScale, in context: CGContext) {
        let blocks = store.visibleBlocks
        guard !blocks.isEmpty else { return }

        let cell = Double(ExploredGrid.cellSize)
        let onScreen = cell * Double(zoomScale)
        let factor = onScreen >= 2 ? 1 : (onScreen * 8 >= 2 ? 8 : 64)
        // Muy alejado, cada bloque mide al menos 2 puntos para que no desaparezca.
        let minimum = 2 / Double(zoomScale)

        let path = CGMutablePath()
        for key in keys(in: mapRect, of: blocks) {
            guard let mask = blocks[key] else { continue }
            let origin = ExploredGrid.origin(ofBlock: key)
            for run in mask.runs(factor: factor) {
                let area = MKMapRect(
                    x: origin.x + Double(run.x * factor) * cell,
                    y: origin.y + Double(run.y * factor) * cell,
                    width: max(Double(run.length * factor) * cell, minimum),
                    height: max(Double(factor) * cell, minimum))
                path.addRect(rect(for: area))
            }
        }
        context.setShouldAntialias(false)
        context.setFillColor(red: 0.0, green: 0.65, blue: 0.6, alpha: 0.35)
        context.addPath(path)
        context.fillPath()
    }

    private func keys(in mapRect: MKMapRect, of blocks: [Int: BlockMask]) -> [Int] {
        let size = Double(ExploredGrid.blockSize)
        let minX = max(0, Int(mapRect.minX / size)), maxX = max(0, Int(mapRect.maxX / size))
        let minY = max(0, Int(mapRect.minY / size)), maxY = max(0, Int(mapRect.maxY / size))
        guard minX <= maxX, minY <= maxY else { return [] }

        // Con el zoom muy alejado sale más barato recorrer los bloques que existen.
        if (maxX - minX + 1) * (maxY - minY + 1) > blocks.count {
            return blocks.keys.filter {
                (minX...maxX).contains($0 >> 14) && (minY...maxY).contains($0 & 0x3FFF)
            }
        }
        return (minX...maxX).flatMap { x in (minY...maxY).map { ExploredGrid.blockKey(x: x, y: $0) } }
    }
}
