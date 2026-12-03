extends Node2D
## Debug view of the world grid. F3 (the toggle_overlay action) cycles
## between off, heat and charge.
##
## Heat: hot cells are tinted red, cold ones blue. Spills and gas clouds show
## their own temperature, and the cell under the mouse shows its temperature.
##
## Charge: charged cells are tinted yellow, and conductive cells are outlined.
## The cell under the mouse shows its charge.

@export var grid: WorldGrid

## Cells this much hotter than room temperature get the strongest red.
const HOT_RANGE := 280.0
## Cells this much colder get the strongest blue.
const COLD_RANGE := 50.0
const MAX_ALPHA := 0.55

enum Mode { OFF, HEAT, CHARGE }
var mode := Mode.OFF


func _ready() -> void:
	visible = false
	z_index = 4  # Over the floor, spills, walls and player.


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_overlay"):
		mode = (mode + 1) % Mode.size() as Mode
		visible = mode != Mode.OFF


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


func _draw() -> void:
	if mode == Mode.CHARGE:
		_draw_charge()
		return
	var size := Vector2(grid.cell_size, grid.cell_size)
	for y in grid.rect.size.y:
		for x in grid.rect.size.x:
			var cell := grid.rect.position + Vector2i(x, y)
			var i := grid.index_of(cell)
			if grid.solid[i]:
				continue
			var difference := grid.temperature[i] - Heat.AMBIENT
			if absf(difference) < 0.5:
				continue
			var color := Color(1.0, 0.25, 0.0) if difference > 0.0 else Color(0.3, 0.6, 1.0)
			var strength := difference / HOT_RANGE if difference > 0.0 else -difference / COLD_RANGE
			color.a = clampf(strength, 0.05, 1.0) * MAX_ALPHA
			draw_rect(Rect2(Vector2(cell) * size, size), color)

	var font := ThemeDB.fallback_font
	for host in get_tree().get_nodes_in_group("hosts"):
		if host is Node2D and not host.host_chambers().is_empty():
			_label(font, host.global_position + Vector2(-8, -6), Heat.format(host.host_chambers()[0].temperature))
	var mouse := get_global_mouse_position()
	_label(font, mouse + Vector2(6, -4), Heat.format(grid.temperature_at(mouse)))


func _draw_charge() -> void:
	var size := Vector2(grid.cell_size, grid.cell_size)
	for y in grid.rect.size.y:
		for x in grid.rect.size.x:
			var cell := grid.rect.position + Vector2i(x, y)
			var i := grid.index_of(cell)
			var area := Rect2(Vector2(cell) * size, size)
			if grid.charge[i] > 0.0:
				draw_rect(area, Color(1.0, 0.95, 0.3, clampf(grid.charge[i] / WorldGrid.MAX_CHARGE, 0.05, 1.0) * MAX_ALPHA))
			if grid.conductive[i]:
				draw_rect(area.grow(-1.0), Color(0.4, 0.8, 1.0, 0.5), false, 1.0)
	var mouse := get_global_mouse_position()
	_label(ThemeDB.fallback_font, mouse + Vector2(6, -4), "charge %d" % roundi(grid.charge_at(mouse)))


func _label(font: Font, at: Vector2, text: String) -> void:
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, 3, Color.BLACK)
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color.WHITE)
