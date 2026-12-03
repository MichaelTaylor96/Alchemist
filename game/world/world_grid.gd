class_name WorldGrid
extends Node
## A coarse grid laid over the level, one cell per tile. Each cell holds a
## temperature in °C. Every tick (see Reactions) heat spreads between
## neighboring cells and drifts back toward room temperature. Wall cells
## don't hold or pass heat.
##
## Charge will be added to the cells in step 5d.

## How much heat a cell holds per °C, as if it were this many mL of a
## heat-capacity-1 ingredient. See Heat.
const CELL_HEAT_CAPACITY := 100.0

## The walls of the level. The grid covers their area, and their cells are solid.
@export var walls: TileMapLayer
## How fast heat spreads: each tick a cell moves this share of the difference
## toward each neighbor. Must stay below 0.25 or the numbers blow up.
@export_range(0.0, 0.24) var conduction: float = 0.1
## How fast cells drift back to room temperature: the share of the gap closed
## each tick.
@export_range(0.0, 0.2) var cooling: float = 0.01

## Size of a cell in pixels.
var cell_size := 16
## The cells the grid covers, in cell coordinates.
var rect := Rect2i()
## Temperature of every cell, row by row.
var temperature := PackedFloat32Array()
## 1 for wall cells, 0 for open ones.
var solid := PackedByteArray()
## Cells pinned to a temperature by a heat source: cell index -> °C.
var _held: Dictionary[int, float] = {}


func _enter_tree() -> void:
	add_to_group("world_grid")


func _ready() -> void:
	if walls:
		cell_size = walls.tile_set.tile_size.x
		setup(walls.get_used_rect(), walls.get_used_cells())


## Sizes the grid to cover `area` and marks `solid_cells` as walls. Everything
## starts at room temperature.
func setup(area: Rect2i, solid_cells: Array[Vector2i]) -> void:
	rect = area
	solid.resize(rect.size.x * rect.size.y)
	solid.fill(0)
	for cell in solid_cells:
		var i := index_of(cell)
		if i >= 0:
			solid[i] = 1
	reset()


## Puts every cell back to room temperature, except the held ones.
func reset() -> void:
	temperature.resize(rect.size.x * rect.size.y)
	temperature.fill(Heat.AMBIENT)
	for i in _held:
		temperature[i] = _held[i]


## The cell a point in the level falls in.
func cell_of(point: Vector2) -> Vector2i:
	return Vector2i((point / cell_size).floor())


## The cell's position in `temperature` and `solid`, or -1 if it's off the grid.
func index_of(cell: Vector2i) -> int:
	if not rect.has_point(cell):
		return -1
	var local := cell - rect.position
	return local.y * rect.size.x + local.x


func is_open(cell: Vector2i) -> bool:
	var i := index_of(cell)
	return i >= 0 and solid[i] == 0


## The temperature at a point. Off the grid it's room temperature.
func temperature_at(point: Vector2) -> float:
	var i := index_of(cell_of(point))
	return temperature[i] if i >= 0 else Heat.AMBIENT


## Adds heat to the cell at a point, or removes it if `heat` is negative.
func add_heat(point: Vector2, heat: float) -> void:
	var i := index_of(cell_of(point))
	if i >= 0 and solid[i] == 0 and not _held.has(i):
		temperature[i] += heat / CELL_HEAT_CAPACITY


## Pins the cell at a point to a temperature, like a fire or a block of ice.
func hold(point: Vector2, celsius: float) -> void:
	var i := index_of(cell_of(point))
	if i >= 0:
		_held[i] = celsius
		temperature[i] = celsius


## Stops pinning the cell at a point.
func release(point: Vector2) -> void:
	_held.erase(index_of(cell_of(point)))


## One tick of heat spreading and cooling.
func step() -> void:
	var next := temperature.duplicate()
	var width := rect.size.x
	var height := rect.size.y
	for y in height:
		for x in width:
			var i := y * width + x
			if solid[i]:
				continue
			var t := temperature[i]
			var flow := 0.0
			if x > 0 and not solid[i - 1]:
				flow += temperature[i - 1] - t
			if x < width - 1 and not solid[i + 1]:
				flow += temperature[i + 1] - t
			if y > 0 and not solid[i - width]:
				flow += temperature[i - width] - t
			if y < height - 1 and not solid[i + width]:
				flow += temperature[i + width] - t
			next[i] = t + flow * conduction + (Heat.AMBIENT - t) * cooling
	for i in _held:
		next[i] = _held[i]
	temperature = next


## Trades heat between a chamber and the cell at `point`. `coupling` is the
## share of the way both move toward an even temperature, from 0 to 1. Heat
## isn't created or lost, except that held cells never change.
func exchange(chamber: Chamber, point: Vector2, coupling: float) -> void:
	var i := index_of(cell_of(point))
	var chamber_capacity := chamber.heat_capacity()
	if i < 0 or solid[i] or chamber_capacity <= 0.0:
		return
	var even := (chamber.temperature * chamber_capacity + temperature[i] * CELL_HEAT_CAPACITY) \
			/ (chamber_capacity + CELL_HEAT_CAPACITY)
	var change := (even - chamber.temperature) * coupling
	chamber.temperature += change
	if not _held.has(i):
		temperature[i] -= change * chamber_capacity / CELL_HEAT_CAPACITY
