// Comprobación de la cuadrícula. CI: swiftc ExploredGrid.swift DestinationPlanner.swift Tests/main.swift
import Foundation

func total(_ grid: ExploredGrid, factor: Int = 1) -> Int {
    grid.blocks.values.flatMap { $0.runs(factor: factor) }.reduce(0) { $0 + $1.length }
}

var grid = ExploredGrid()
let inside = Double(ExploredGrid.blockSize * 10 + ExploredGrid.cellSize * 20)
precondition(grid.mark(x: inside, y: inside).count == 1)
precondition(total(grid) == 9, "cada punto marca 3x3")
precondition(grid.mark(x: inside, y: inside).isEmpty, "repetir no cambia nada")
precondition(total(grid, factor: 8) >= 1 && total(grid, factor: 64) == 1)

// Pintado hasta la subcelda +1; se considera cerca hasta 3 más allá.
let step = Double(ExploredGrid.cellSize)
precondition(grid.isExplored(nearX: inside + 4 * step, y: inside), "a 3 subceldas cuenta")
precondition(!grid.isExplored(nearX: inside + 5 * step, y: inside), "a 4 subceldas no cuenta")

var corner = ExploredGrid()
let edge = Double(ExploredGrid.blockSize * 10)
precondition(corner.mark(x: edge, y: edge).count == 4, "una esquina toca 4 bloques")
precondition(total(corner) == 9)

var origin = ExploredGrid()
origin.mark(x: 0, y: 0)
precondition(total(origin) == 4, "fuera del mundo no se marca")

var full = BlockMask()
full.rows[3] = .max
full.rows[5] = (1 << 0) | (1 << 2) | (1 << 63)
precondition(full.runs(factor: 1) == [
    .init(x: 0, y: 3, length: 64),
    .init(x: 0, y: 5, length: 1), .init(x: 2, y: 5, length: 1), .init(x: 63, y: 5, length: 1),
])
precondition(BlockMask(data: full.data) == full && full.data.count == 512)
precondition(BlockMask(data: Data(count: 10)) == nil)

let key = ExploredGrid.blockKey(x: 8000, y: 6000)
precondition(ExploredGrid.origin(ofBlock: key) == (Double(8000 * ExploredGrid.blockSize), Double(6000 * ExploredGrid.blockSize)))

// Planificador
typealias Planner = DestinationPlanner
precondition(Planner.averageSpeed(of: []) == nil)
precondition(Planner.averageSpeed(of: [(2_000, 1_800)]) == nil, "un paseo a pie no cuenta")
precondition(abs(Planner.averageSpeed(of: [(20_000, 3_600), (2_000, 1_800)])! - 20) < 0.001)
precondition(abs(Planner.averageSpeed(of: [(20_000, 3_600), (60_000, 3_600)])! - 20) < 0.001, "el coche no cuenta")
// Rutas reales medidas en Apple Maps el 2026-12-31
precondition(!Planner.isCarRoute(meters: 37_000, seconds: 123 * 60, hasHighways: false), "Soria-Almazán en bici")
precondition(Planner.isCarRoute(meters: 45_900, seconds: 40 * 60, hasHighways: false), "Soria-Almazán en coche")
precondition(Planner.isCarRoute(meters: 15_800, seconds: 60 * 60, hasHighways: true), "con autopista, siempre coche")
precondition(abs(Planner.radius(roundTrip: 27_000, detours: []) - 10_000) < 0.001)
precondition(abs(Planner.radius(roundTrip: 30_000, detours: [1.2, 1.5, 9]) - 10_000) < 0.001, "usa la mediana")
precondition(Planner.fits(oneWay: 12_750, roundTrip: 30_000) && Planner.fits(oneWay: 17_250, roundTrip: 30_000))
// 1 h a 20 km/h = 20 km en total = 10 de ida: se divide entre 2 una sola vez.
let hour = Planner.roundTrip(minutes: 60, speed: 20)
precondition(hour == 20_000)
precondition(abs(Planner.radius(roundTrip: hour, detours: []) * Planner.defaultDetour - 10_000) < 0.001)
precondition(Planner.fits(oneWay: 10_000, roundTrip: hour))
precondition(!Planner.fits(oneWay: 5_000, roundTrip: hour) && !Planner.fits(oneWay: 20_000, roundTrip: hour))
precondition(!Planner.fits(oneWay: 12_700, roundTrip: 30_000) && !Planner.fits(oneWay: 17_300, roundTrip: 30_000))

var east = ExploredGrid()
for index in 0...200 { east.mark(x: inside + Double(index) * step, y: inside) }
let bearings = Planner.bearings(in: east, x: inside, y: inside, radius: 200 * step, offset: 0)
precondition(bearings.count == 12 && abs(bearings[11] - .pi / 2) < 0.001, "el este, ya explorado, va el último")

let known = (x: inside + 200 * step, y: inside)
precondition(Planner.newFraction(of: [(inside, inside), known], in: east) == 0)
let half = Planner.newFraction(of: [(inside, inside), (inside + 400 * step, inside)], in: east)
precondition((0.48...0.52).contains(half), "la mitad es nueva")
precondition(Planner.newFraction(of: [], in: east) == 0)

print("Cuadrícula y planificador correctos")
