class_name WorldGrid
extends Node
## A coarse grid laid over the level, one cell per tile. Each cell holds a
## temperature in °C and an electric charge from 0 to 100. Every tick (see
## Reactions) heat spreads between neighboring cells and drifts back toward
## room temperature. Wall cells don't hold or pass heat.
##
## Charge fades fast. It only travels through conductive cells: ones covered
## by a spill of a conductive ingredient, such as Brine. Charge put anywhere
## on a connected patch of those reaches the whole patch at once, the way a
## wire works.

## The most charge a cell can hold.
const MAX_CHARGE := 100.0
## Share of a cell's charge kept each tick. 0.87 halves it in about half a second.
const CHARGE_KEPT := 0.87

## How much heat a cell holds per °C, as if it were this many mL of a
## heat-capacity-1 ingredient. See Heat.
const CELL_HEAT_CAPACITY := 10.0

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
## Electric charge of every cell, 0 to MAX_CHARGE.
var charge := PackedFloat32Array()
## 1 for cells that conduct charge this tick. Reactions marks them every tick.
var conductive := PackedByteArray()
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


## Puts every cell back to room temperature, except the held ones, and
## clears all charge.
func reset() -> void:
	temperature.resize(rect.size.x * rect.size.y)
	temperature.fill(Heat.AMBIENT)
	charge.resize(rect.size.x * rect.size.y)
	charge.fill(0.0)
	conductive.resize(rect.size.x * rect.size.y)
	conductive.fill(0)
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


## The charge at a point. Off the grid it's 0.
func charge_at(point: Vector2) -> float:
	var i := index_of(cell_of(point))
	return charge[i] if i >= 0 else 0.0


## Adds charge to the cell at a point, up to MAX_CHARGE.
func add_charge(point: Vector2, amount: float) -> void:
	var i := index_of(cell_of(point))
	if i >= 0 and solid[i] == 0:
		charge[i] = clampf(charge[i] + amount, 0.0, MAX_CHARGE)


## Forgets which cells conduct. Reactions calls this every tick, then marks
## the cells under conductive spills again.
func clear_conductive() -> void:
	conductive.fill(0)


## Marks every open cell within `radius` of a point as conductive. The cell
## at the point itself is always included.
func mark_conductive(point: Vector2, radius: float) -> void:
	var center := cell_of(point)
	var reach := ceili(radius / cell_size)
	for y in range(-reach, reach + 1):
		for x in range(-reach, reach + 1):
			var cell := center + Vector2i(x, y)
			var middle := (Vector2(cell) + Vector2(0.5, 0.5)) * cell_size
			if (cell == center or middle.distance_to(point) <= radius) and is_open(cell):
				conductive[index_of(cell)] = 1


## One tick of charge: every connected patch of conductive cells takes on the
## highest charge in it or right next to it (so charge dropped beside the end
## of a wire still gets in), then all charge fades.
func step_charge() -> void:
	var width := rect.size.x
	var seen := PackedByteArray()
	seen.resize(charge.size())
	for start in charge.size():
		if conductive[start] == 0 or seen[start]:
			continue
		# Find the whole patch, and its highest charge.
		var patch: Array[int] = [start]
		seen[start] = 1
		var highest := 0.0
		var next := 0
		while next < patch.size():
			var i := patch[next]
			next += 1
			highest = maxf(highest, charge[i])
			var x := i % width
			for n in [i - 1 if x > 0 else -1, i + 1 if x < width - 1 else -1, i - width, i + width]:
				if n < 0 or n >= charge.size():
					continue
				if conductive[n] == 0:
					highest = maxf(highest, charge[n])
				elif not seen[n]:
					seen[n] = 1
					patch.append(n)
		for i in patch:
			charge[i] = highest
	for i in charge.size():
		charge[i] *= CHARGE_KEPT
		if charge[i] < 0.1:
			charge[i] = 0.0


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
