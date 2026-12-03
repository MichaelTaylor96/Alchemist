extends CanvasLayer
## The mixing bench: a screen where you hand-pour ingredients from bottles on a
## shelf into a vessel (a flask, for now). Tab (the toggle_mixing action) opens and closes it, and
## the game world pauses while it's open.
##
## The bench itself (bottles, flask, stream, splashes) is drawn in code by
## _draw_bench() onto the Canvas node. The buttons and text are normal nodes.

## Pour speed while a bottle is held, in mL per second.
@export var pour_rate: float = Volume.POUR_RATE
## The inventory whose pouch and vessels the bench uses.
@export var inventory: Inventory
## When true (in the chapter), Tab can't open the bench: you have to use an
## alchemy bench in the world. It can still close it.
@export var require_station := false

# Layout in screen pixels. The game renders at 640x360.
const FLASK_BODY := Rect2(290, 90, 60, 160)  # inside of the flask's glass
const NECK_WIDTH := 20.0
const NECK_HEIGHT := 18.0
const SHELF_Y := 300.0                       # top edge of the bottles
const BOTTLE_SIZE := Vector2(20, 32)
const BOTTLE_GAP := 16.0
## A bottle looks full when it holds this much. Only affects the drawing.
const BOTTLE_FULL_ML := 250.0
const GLASS := Color(0.85, 0.92, 1.0, 0.8)

var vessel_index := 0
## The bottle being held down, or null.
var pouring: Ingredient = null
## The bottle under the mouse, or null.
var hovered: Ingredient = null
## How much the liquid's surface is moving, from 0 (still) to 1.
var slosh := 0.0
## The color drawn in the flask. It eases toward the true mixed color, so you
## can watch a new ingredient blend in instead of the color jumping.
var shown_color := Color(0, 0, 0, 0)
var time := 0.0
## Splash droplets, each {pos, vel, color, life}.
var drops: Array[Dictionary] = []

@onready var canvas: Control = $Canvas
@onready var vessel_label: Label = $Canvas/VesselLabel
@onready var info_label: Label = $Canvas/InfoLabel
@onready var contents_label: Label = $Canvas/ContentsLabel


func _ready() -> void:
	add_to_group("mixing_bench")
	layer = 105
	visible = false
	canvas.draw.connect(_draw_bench)
	canvas.gui_input.connect(_on_canvas_input)
	inventory.changed.connect(_refresh_labels)
	$Canvas/PrevButton.pressed.connect(_switch_vessel.bind(-1))
	$Canvas/NextButton.pressed.connect(_switch_vessel.bind(1))
	$Canvas/EmptyButton.pressed.connect(func(): inventory.empty_vessel(_vessel()))
	_refresh_labels()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_mixing") or (visible and event.is_action_pressed("pause")):
		if visible:
			close()
		elif not require_station:
			open()
		get_viewport().set_input_as_handled()


## Shows the bench and pauses the world.
func open() -> void:
	visible = true
	get_tree().paused = true
	pouring = null
	Sfx.ui(&"bench_open")


func close() -> void:
	visible = false
	get_tree().paused = false
	pouring = null
	Sfx.ui(&"bench_close")


func _process(delta: float) -> void:
	if not visible:
		return
	time += delta
	var chamber := _chamber()
	if chamber == null:
		# No vessels left: nothing to pour into or draw.
		pouring = null
		drops.clear()
		canvas.queue_redraw()
		return

	if pouring:
		var poured := inventory.pour(pouring, chamber, pour_rate * delta)
		if poured > 0.0:
			slosh = minf(slosh + delta * 3.0, 1.0)
			if randf() < 0.6:
				_spawn_drop(pouring.color)
		else:
			pouring = null  # The bottle ran dry or the flask is full.

	slosh = move_toward(slosh, 0.0, delta * 0.6)
	var target := chamber.mixed_color()
	if shown_color.a < 0.05:
		shown_color = target  # Nothing to blend from yet.
	else:
		shown_color = shown_color.lerp(target, 1.0 - exp(-2.0 * delta))
	_update_drops(delta)
	canvas.queue_redraw()


func _on_canvas_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var under := _bottle_at(event.position)
		if under != hovered:
			hovered = under
			_refresh_labels()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		pouring = _bottle_at(event.position) if event.pressed and _vessel() else null


## The vessel on the bench, or null if the inventory has none.
func _vessel() -> Vessel:
	if inventory.vessels.is_empty():
		return null
	return inventory.vessels[vessel_index]


## The chamber being poured into, or null if there's no vessel.
## Vessels only have one chamber for now.
func _chamber() -> Chamber:
	var vessel := _vessel()
	return vessel.chambers[0] if vessel else null


func _switch_vessel(step: int) -> void:
	if inventory.vessels.is_empty():
		return
	vessel_index = posmod(vessel_index + step, inventory.vessels.size())
	shown_color = _chamber().mixed_color()
	_refresh_labels()


## Each ingredient in the pouch paired with its bottle's rectangle on the shelf.
func _bottles() -> Array:
	var list := inventory.ingredients.keys()
	var width := list.size() * BOTTLE_SIZE.x + (list.size() - 1) * BOTTLE_GAP
	var x := (640.0 - width) / 2.0
	var result := []
	for ingredient in list:
		result.append([ingredient, Rect2(Vector2(x, SHELF_Y), BOTTLE_SIZE)])
		x += BOTTLE_SIZE.x + BOTTLE_GAP
	return result


func _bottle_at(point: Vector2) -> Ingredient:
	for pair in _bottles():
		if pair[1].grow(3).has_point(point):
			return pair[0]
	return null


func _surface_y() -> float:
	var chamber := _chamber()
	return FLASK_BODY.end.y - chamber.total() / chamber.capacity * FLASK_BODY.size.y


func _spawn_drop(color: Color) -> void:
	var pos := Vector2(FLASK_BODY.get_center().x + randf_range(-6, 6), _surface_y())
	var vel := Vector2(randf_range(-40, 40), randf_range(-90, -40))
	drops.append({"pos": pos, "vel": vel, "color": color, "life": 0.6})


func _update_drops(delta: float) -> void:
	for drop in drops:
		drop.vel.y += 300.0 * delta
		drop.pos += drop.vel * delta
		drop.life -= delta
	drops = drops.filter(func(d): return d.life > 0.0 and d.pos.y < _surface_y() + 2.0)


func _refresh_labels() -> void:
	# Vessels can be removed (thrown) while the bench is closed, so keep the
	# index in range.
	vessel_index = clampi(vessel_index, 0, maxi(inventory.vessels.size() - 1, 0))
	var vessel := _vessel()
	for button in [$Canvas/PrevButton, $Canvas/NextButton, $Canvas/EmptyButton]:
		button.visible = vessel != null
	if vessel == null:
		pouring = null
		vessel_label.text = "No vessels"
		contents_label.text = "You have nothing\nto pour into."
		info_label.text = "Every flask is gone.\n\nF2 (debug reset) gives you new ones.\n\nTab closes the bench."
		return
	vessel_label.text = "%s %d of %d" % [vessel.kind_name(), vessel_index + 1, inventory.vessels.size()]

	var lines: PackedStringArray = []
	var chamber := _chamber()
	for ingredient in chamber.contents:
		lines.append("%s  %s" % [ingredient.display_name, Volume.format(chamber.contents[ingredient])])
	if lines.is_empty():
		lines.append("Empty")
	lines.append("")
	lines.append("%s of %s" % [Volume.format(vessel.total()), Volume.format(vessel.capacity())])
	contents_label.text = "\n".join(lines)

	if hovered:
		info_label.text = "%s\n%s, %s in pouch\n\n%s" % [hovered.display_name, hovered.form_name(),
				Volume.format(inventory.volume_of(hovered)), hovered.description]
	else:
		info_label.text = "Hold a bottle to pour it into the flask.\n\nTab closes the bench."


# --- Drawing -------------------------------------------------------------------

func _draw_bench() -> void:
	canvas.draw_rect(Rect2(0, 0, 640, 360), Color(0.05, 0.04, 0.06))
	canvas.draw_rect(Rect2(0, SHELF_Y + BOTTLE_SIZE.y, 640, 360), Color(0.3, 0.2, 0.14))
	for pair in _bottles():
		if pair[0] != pouring:
			_draw_bottle(pair[1], pair[0], 0.0)
	if _vessel() == null:
		return
	_draw_liquid()
	if pouring:
		_draw_stream(pouring)
	for drop in drops:
		canvas.draw_circle(drop.pos, 1.5, drop.color)
	_draw_flask_glass()
	if pouring:
		# The held bottle, tipped over the flask's neck.
		_draw_bottle(Rect2(Vector2(FLASK_BODY.get_center().x + 4, FLASK_BODY.position.y - NECK_HEIGHT - 38), BOTTLE_SIZE), pouring, 2.3)


func _draw_liquid() -> void:
	if _chamber().is_empty():
		return
	var surface := _surface_y()
	var points := PackedVector2Array([Vector2(FLASK_BODY.position.x, FLASK_BODY.end.y)])
	var x := FLASK_BODY.position.x
	while x <= FLASK_BODY.end.x:
		var wave := sin(x * 0.18 + time * 7.0) * 2.5 + sin(x * 0.07 - time * 4.0) * 1.5
		points.append(Vector2(x, minf(surface + wave * slosh, FLASK_BODY.end.y)))
		x += 3.0
	points.append(Vector2(FLASK_BODY.end.x, FLASK_BODY.end.y))
	canvas.draw_colored_polygon(points, shown_color)


func _draw_stream(ingredient: Ingredient) -> void:
	var top := Vector2(FLASK_BODY.get_center().x, FLASK_BODY.position.y - NECK_HEIGHT - 10)
	var bottom := Vector2(top.x, _surface_y())
	match ingredient.form:
		Ingredient.Form.LIQUID:
			var line := PackedVector2Array()
			var y := top.y
			while y < bottom.y:
				line.append(Vector2(top.x + sin(y * 0.3 + time * 20.0) * 0.8, y))
				y += 4.0
			line.append(bottom)
			canvas.draw_polyline(line, ingredient.color, 3.0)
		Ingredient.Form.POWDER:
			for i in 14:
				var y := top.y + fmod(time * 160.0 + i * 13.0, bottom.y - top.y)
				canvas.draw_circle(Vector2(top.x + sin(i * 2.1) * 2.0, y), 1.0, ingredient.color)
		Ingredient.Form.GAS:
			var faded := Color(ingredient.color, 0.35)
			for i in 6:
				var y := top.y + fmod(time * 60.0 + i * 25.0, bottom.y - top.y)
				canvas.draw_circle(Vector2(top.x + sin(time * 3.0 + i) * 3.0, y), 4.0, faded)


func _draw_flask_glass() -> void:
	var b := FLASK_BODY
	var neck_left := b.get_center().x - NECK_WIDTH / 2.0
	var neck_right := neck_left + NECK_WIDTH
	var outline := PackedVector2Array([
		Vector2(neck_left, b.position.y - NECK_HEIGHT), Vector2(neck_left, b.position.y),
		Vector2(b.position.x, b.position.y + 10), Vector2(b.position.x, b.end.y),
		Vector2(b.end.x, b.end.y), Vector2(b.end.x, b.position.y + 10),
		Vector2(neck_right, b.position.y), Vector2(neck_right, b.position.y - NECK_HEIGHT),
	])
	canvas.draw_polyline(outline, GLASS, 2.0)
	canvas.draw_line(Vector2(b.position.x + 5, b.position.y + 16), Vector2(b.position.x + 5, b.end.y - 8), Color(1, 1, 1, 0.25), 2.0)


## Draws a bottle with its fill level. `tilt` is in radians, for the held bottle.
func _draw_bottle(rect: Rect2, ingredient: Ingredient, tilt: float) -> void:
	canvas.draw_set_transform(rect.get_center(), tilt)
	var body := Rect2(-rect.size / 2.0 + Vector2(0, 6), rect.size - Vector2(0, 6))
	var level := clampf(inventory.volume_of(ingredient) / BOTTLE_FULL_ML, 0.0, 1.0)
	var fill := Rect2(body.position.x, body.end.y - body.size.y * level, body.size.x, body.size.y * level)
	canvas.draw_rect(fill, ingredient.color)
	canvas.draw_rect(body, GLASS, false, 1.0)
	canvas.draw_rect(Rect2(-3, -rect.size.y / 2.0, 6, 6), GLASS, false, 1.0)
	if ingredient == hovered and tilt == 0.0:
		canvas.draw_rect(body.grow(2), Color(1, 1, 0.6), false, 1.0)
	canvas.draw_set_transform(Vector2.ZERO)
