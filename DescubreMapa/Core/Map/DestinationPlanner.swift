// Cálculos del planificador. Solo Foundation: se comprueban en CI sin simulador.
import Foundation

enum DestinationPlanner {
    static let defaultDetour = 1.35     // metros de ruta por metro en línea recta
    static let tolerance = 0.15

    /// Velocidad media en km/h; nil con menos de 10 minutos de historial. No cuentan los paseos a pie (< 8) ni los trayectos en coche (> 35).
    static func averageSpeed(of rides: [(meters: Double, seconds: Double)]) -> Double? {
        let cycling = rides.filter { $0.seconds > 0 && (8...35).contains($0.meters / $0.seconds * 3.6) }
        let seconds = cycling.reduce(0) { $0 + $1.seconds }
        guard seconds >= 600 else { return nil }
        return cycling.reduce(0) { $0 + $1.meters } / seconds * 3.6
    }

    /// Ruta de coche según lo que tarda Apple en hacerla. Las ciclistas salen a 15-17 km/h.
    static func isCarRoute(meters: Double, seconds: Double, hasHighways: Bool) -> Bool {
        hasHighways || meters > seconds * 28 / 3.6
    }

    /// Metros en total, ida y vuelta, que caben en ese tiempo.
    static func roundTrip(minutes: Double, speed: Double) -> Double {
        minutes / 60 * speed * 1000
    }

    /// Distancia en línea recta al destino. Usa la mediana de los rodeos ya medidos.
    static func radius(roundTrip: Double, detours: [Double]) -> Double {
        let detour = detours.isEmpty ? defaultDetour : detours.sorted()[detours.count / 2]
        return roundTrip / 2 / min(2.5, max(1.05, detour))
    }

    static func fits(oneWay: Double, roundTrip: Double) -> Bool {
        abs(oneWay * 2 - roundTrip) <= roundTrip * tolerance
    }

    /// 12 rumbos en radianes desde el norte, de menos a más explorado.
    static func bearings(in grid: ExploredGrid, x: Double, y: Double, radius: Double, offset: Double) -> [Double] {
        (0..<12)
            .map { offset + Double($0) * .pi / 6 }
            .shuffled() // a igualdad, que no salgan siempre los mismos
            .map { bearing -> (bearing: Double, explored: Int) in
                let explored = (10...40).filter { step in
                    let end = point(x: x, y: y, bearing: bearing, distance: radius * Double(step) / 40)
                    return grid.isExplored(nearX: end.x, y: end.y)
                }
                return (bearing, explored.count)
            }
            .sorted { $0.explored < $1.explored }
            .map(\.bearing)
    }

    static func point(x: Double, y: Double, bearing: Double, distance: Double) -> (x: Double, y: Double) {
        (x + sin(bearing) * distance, y - cos(bearing) * distance)
    }

    /// Parte de las subceldas de la ruta (0...1) por las que aún no se ha pasado.
    static func newFraction(of route: [(x: Double, y: Double)], in grid: ExploredGrid) -> Double {
        let size = Double(ExploredGrid.cellSize)
        var cells: Set<Int> = []
        var new = 0
        for (start, end) in zip(route, route.dropFirst()) {
            let dx = end.x - start.x, dy = end.y - start.y
            let steps = max(1, Int((max(abs(dx), abs(dy)) / size * 2).rounded(.up)))
            for step in 0...steps {
                let t = Double(step) / Double(steps)
                let cellX = Int((start.x + dx * t) / size), cellY = Int((start.y + dy * t) / size)
                guard cells.insert(cellX << 20 | cellY).inserted else { continue }
                if !grid.contains(cellX: cellX, cellY: cellY) { new += 1 }
            }
        }
        return cells.isEmpty ? 0 : Double(new) / Double(cells.count)
    }
}
