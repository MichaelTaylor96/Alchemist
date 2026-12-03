extends GutTest
## Tests for how heat moves around the world grid and in and out of chambers.

var grid: WorldGrid


## A 5x5 grid with no walls. Each test turns cooling off unless it's
## testing cooling, so heat stays put long enough to measure.
func before_each() -> void:
	grid = WorldGrid.new()
	grid.cell_size = 16
	grid.setup(Rect2i(0, 0, 5, 5), [])
	grid.cooling = 0.0
	add_child_autofree(grid)


## The point at the middle of a cell.
func center(x: int, y: int) -> Vector2:
	return Vector2(x * 16 + 8, y * 16 + 8)


func total_heat() -> float:
	var sum := 0.0
	for t in grid.temperature:
		sum += t
	return sum


func test_starts_at_room_temperature() -> void:
	assert_eq(grid.temperature_at(center(2, 2)), Heat.AMBIENT)


func test_heat_spreads_to_neighbors() -> void:
	grid.add_heat(center(2, 2), 100.0 * WorldGrid.CELL_HEAT_CAPACITY)
	grid.step()
	assert_gt(grid.temperature_at(center(1, 2)), Heat.AMBIENT, "left neighbor warmed")
	assert_gt(grid.temperature_at(center(2, 3)), Heat.AMBIENT, "lower neighbor warmed")
	assert_eq(grid.temperature_at(center(0, 0)), Heat.AMBIENT, "far corner not reached in one tick")


func test_spreading_keeps_total_heat_without_cooling() -> void:
	grid.add_heat(center(2, 2), 300.0 * WorldGrid.CELL_HEAT_CAPACITY)
	var before := total_heat()
	for i in 50:
		grid.step()
	assert_almost_eq(total_heat(), before, 0.01)


func test_cooling_returns_to_room_temperature() -> void:
	grid.cooling = 0.05
	grid.add_heat(center(2, 2), 200.0 * WorldGrid.CELL_HEAT_CAPACITY)
	for i in 400:
		grid.step()
	assert_almost_eq(grid.temperature_at(center(2, 2)), Heat.AMBIENT, 0.1)


func test_walls_block_heat() -> void:
	# A wall down column 2 splits the grid into a left and a right side.
	var wall: Array[Vector2i] = []
	for y in 5:
		wall.append(Vector2i(2, y))
	grid.setup(Rect2i(0, 0, 5, 5), wall)
	grid.add_heat(center(1, 2), 100.0 * WorldGrid.CELL_HEAT_CAPACITY)
	for i in 30:
		grid.step()
	assert_eq(grid.temperature_at(center(3, 2)), Heat.AMBIENT, "the far side stays cool")
	assert_eq(grid.temperature_at(center(2, 2)), Heat.AMBIENT, "the wall itself holds no heat")


func test_held_cell_keeps_its_temperature() -> void:
	grid.hold(center(2, 2), 300.0)
	for i in 20:
		grid.step()
	assert_eq(grid.temperature_at(center(2, 2)), 300.0)
	assert_gt(grid.temperature_at(center(2, 1)), Heat.AMBIENT, "its neighbor warmed")


func test_reset_keeps_held_cells() -> void:
	grid.hold(center(2, 2), 300.0)
	grid.add_heat(center(0, 0), 50.0 * WorldGrid.CELL_HEAT_CAPACITY)
	grid.reset()
	assert_eq(grid.temperature_at(center(0, 0)), Heat.AMBIENT)
	assert_eq(grid.temperature_at(center(2, 2)), 300.0)


func test_off_grid_is_room_temperature() -> void:
	assert_eq(grid.temperature_at(Vector2(-100, -100)), Heat.AMBIENT)


func test_exchange_keeps_total_heat() -> void:
	var chamber := make_chamber(50.0, 100.0)
	var point := center(2, 2)
	var before := chamber.temperature * chamber.heat_capacity() \
			+ grid.temperature_at(point) * WorldGrid.CELL_HEAT_CAPACITY
	grid.exchange(chamber, point, 0.5)
	var after := chamber.temperature * chamber.heat_capacity() \
			+ grid.temperature_at(point) * WorldGrid.CELL_HEAT_CAPACITY
	assert_lt(chamber.temperature, 100.0, "the chamber cooled")
	assert_gt(grid.temperature_at(point), Heat.AMBIENT, "the cell warmed")
	assert_almost_eq(after, before, 0.01)


func test_exchange_reaches_an_even_temperature() -> void:
	var chamber := make_chamber(100.0, 80.0)
	var point := center(2, 2)
	for i in 100:
		grid.exchange(chamber, point, 0.5)
	assert_almost_eq(chamber.temperature, grid.temperature_at(point), 0.01)


func test_bigger_spill_warms_more_slowly() -> void:
	var small := make_chamber(10.0, Heat.AMBIENT)
	var big := make_chamber(200.0, Heat.AMBIENT)
	grid.hold(center(1, 1), 300.0)
	grid.hold(center(3, 3), 300.0)
	grid.exchange(small, center(1, 1), 0.5)
	grid.exchange(big, center(3, 3), 0.5)
	assert_gt(small.temperature, big.temperature)


func test_mixing_averages_temperature() -> void:
	var chamber := make_chamber(50.0, 80.0)
	chamber.add(chamber.contents.keys()[0], 50.0, Levels.at(20.0))
	assert_almost_eq(chamber.temperature, 50.0, 0.01)


## A chamber holding `volume` mL of a plain heat-capacity-1 ingredient at
## `celsius`.
func make_chamber(volume: float, celsius: float) -> Chamber:
	var ingredient := Ingredient.new()
	ingredient.display_name = "Test liquid"
	var chamber := Chamber.new()
	chamber.capacity = 1000.0
	chamber.add(ingredient, volume, Levels.at(celsius))
	return chamber
