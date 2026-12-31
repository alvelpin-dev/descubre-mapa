// Comprobación de la cuadrícula. CI: swiftc ExploredGrid.swift Tests/main.swift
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

print("Cuadrícula correcta")
