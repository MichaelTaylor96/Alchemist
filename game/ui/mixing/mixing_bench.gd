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
var _glug := 0.0

@onready var canvas: Control = $Canvas
@onready var vessel_label: Label = $Canvas/VesselLabel
@onready var info_label: Label = $Canvas/InfoLabel
@onready var contents_label: Label = $Canvas/ContentsLabel


func _ready() -> void:
	add_to_group("mixing_bench")
	layer = 112
	canvas.theme = UiTheme.get_theme()
	$Canvas/Title.text = "Alchemy Bench"
	$Canvas/Title.add_theme_font_override("font", UiTheme.TITLE_FONT)
	$Canvas/Title.add_theme_font_size_override("font_size", 28)
	for l in [info_label, contents_label, vessel_label]:
		l.add_theme_font_size_override("font_size", 11)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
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
			Game.stats.brewed_ml += poured
			_glug -= delta
			if _glug <= 0.0:
				_glug = 0.5
				Sfx.ui(&"pour", -6.0, randf_range(0.9, 1.1))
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
				Volume.format(inventory.volume_of(hovered)), _rules_text(hovered)]
	else:
		var notes: PackedStringArray = []
		for ingredient in chamber.contents:
			notes.append("%s: %s" % [ingredient.display_name, _rules_text(ingredient)])
		info_label.text = "Hold a bottle to pour it into the flask.\n\n%s\n\nEsc closes the bench." % "\n".join(notes)


## What an ingredient does, in a few words per rule, such as
## "aggravated: +150 heat; temperature above 50 °C: +600 heat".
func _rules_text(ingredient: Ingredient) -> String:
	var parts: PackedStringArray = []
	for rule in ingredient.rules:
		if rule.trigger and rule.effect:
			parts.append("%s → %s" % [rule.trigger.describe(), rule.effect.describe(1.0).replace("+", "")])
	return "; ".join(parts) if not parts.is_empty() else "does nothing on its own"


# --- Drawing -------------------------------------------------------------------

const WOOD_DARK := Color(0.12, 0.075, 0.06)
const WOOD := Color(0.2, 0.13, 0.09)
const TABLE := Color(0.32, 0.21, 0.13)


func _draw_bench() -> void:
	_draw_room()
	for pair in _bottles():
		if pair[0] != pouring:
			_draw_bottle(pair[1], pair[0], 0.0)
	if _vessel() == null:
		return
	_draw_flask_back()
	_draw_liquid()
	if pouring:
		_draw_stream(pouring)
	for drop in drops:
		canvas.draw_circle(drop.pos, 1.5, drop.color)
		canvas.draw_rect(Rect2(drop.pos - Vector2(0.5, 0.5), Vector2.ONE), drop.color.lightened(0.4))
	_draw_flask_glass()
	_draw_flask_effects()
	_draw_gauges()
	if pouring:
		# The held bottle, tipped over the flask's neck.
		_draw_bottle(Rect2(Vector2(FLASK_BODY.get_center().x + 4, FLASK_BODY.position.y - NECK_HEIGHT - 38), BOTTLE_SIZE), pouring, 2.3)


## The workshop: plank wall, a shelf, the table top and a flickering candle.
func _draw_room() -> void:
	canvas.draw_rect(Rect2(0, 0, 640, 360), WOOD_DARK)
	var x := 0.0
	var i := 0
	while x < 640.0:
		var w := 22.0 + float((i * 7) % 9)
		var shade := 0.9 + 0.1 * sin(i * 2.3)
		canvas.draw_rect(Rect2(x, 0, w - 1, SHELF_Y), Color(WOOD.r * shade, WOOD.g * shade, WOOD.b * shade))
		canvas.draw_rect(Rect2(x + w - 1, 0, 1, SHELF_Y), WOOD_DARK)
		# knots and grain
		canvas.draw_rect(Rect2(x + 5 + (i * 13) % 11, 40 + (i * 37) % 180, 3, 2), WOOD_DARK)
		x += w
		i += 1
	# candle glow on the wall, behind everything else
	var flick := 0.9 + 0.1 * sin(time * 9.0) + 0.05 * sin(time * 23.0)
	var soft := Fx.light_texture()
	canvas.draw_texture_rect(soft, Rect2(Vector2(40, 60) - Vector2(140, 140) * flick, Vector2(280, 280) * flick), false, Color(1.0, 0.6, 0.25, 0.22))
	var flask_glow := shown_color if _vessel() and not _chamber().is_empty() else Color(0.5, 0.6, 0.7)
	canvas.draw_texture_rect(soft, Rect2(FLASK_BODY.get_center() - Vector2(130, 130), Vector2(260, 260)), false, Color(flask_glow, 0.18))
	# the table top
	var top := SHELF_Y + BOTTLE_SIZE.y
	canvas.draw_rect(Rect2(0, top, 640, 360 - top), TABLE)
	canvas.draw_rect(Rect2(0, top, 640, 2), TABLE.lightened(0.25))
	canvas.draw_rect(Rect2(0, top + 2, 640, 1), TABLE.darkened(0.4))
	for k in 6:
		canvas.draw_rect(Rect2(0, top + 8 + k * 5, 640, 1), Color(TABLE.darkened(0.2), 0.5))
	# candle
	var c := Vector2(40, 290)
	canvas.draw_rect(Rect2(c.x - 5, c.y, 10, top - c.y), Color(0.86, 0.8, 0.66))
	canvas.draw_rect(Rect2(c.x - 5, c.y, 3, top - c.y), Color(0.95, 0.92, 0.82))
	canvas.draw_rect(Rect2(c.x - 8, top - 4, 16, 4), Color(0.5, 0.4, 0.25))
	canvas.draw_line(c, c + Vector2(0, -4), Color(0.1, 0.08, 0.06), 1.0)
	var fl := c + Vector2(sin(time * 7.0) * 0.8, -9)
	canvas.draw_circle(fl, 3.5 * flick, Color(1.0, 0.55, 0.15, 0.8))
	canvas.draw_circle(fl + Vector2(0, 1), 2.0, Color(1.0, 0.95, 0.7))
	canvas.draw_texture_rect(soft, Rect2(fl - Vector2(18, 18), Vector2(36, 36)), false, Color(1.0, 0.7, 0.3, 0.35))


## A soft glow of the mixture's colour behind the flask.
func _draw_flask_back() -> void:
	var b := FLASK_BODY
	canvas.draw_rect(b, Color(0.05, 0.06, 0.08, 0.55))


func _draw_liquid() -> void:
	if _chamber().is_empty():
		return
	var surface := _surface_y()
	var b := FLASK_BODY
	var points := PackedVector2Array([Vector2(b.position.x, b.end.y)])
	var x := b.position.x
	while x <= b.end.x:
		var wave := sin(x * 0.18 + time * 7.0) * 2.5 + sin(x * 0.07 - time * 4.0) * 1.5
		points.append(Vector2(x, minf(surface + wave * slosh + sin(x * 0.1 + time * 1.5) * 0.8, b.end.y)))
		x += 2.0
	points.append(Vector2(b.end.x, b.end.y))
	canvas.draw_colored_polygon(points, shown_color.darkened(0.15))
	# Depth: darker toward the bottom.
	var depth := b.end.y - surface
	for k in 6:
		var y := surface + depth * (0.4 + k * 0.1)
		canvas.draw_rect(Rect2(b.position.x, y, b.size.x, b.end.y - y), Color(0, 0, 0, 0.05))
	# Surface highlight (meniscus).
	var top_line := PackedVector2Array()
	for p in points.slice(1, points.size() - 1):
		top_line.append(p)
	canvas.draw_polyline(top_line, shown_color.lightened(0.45), 1.0)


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
			canvas.draw_polyline(line, ingredient.color.darkened(0.3), 4.0)
			canvas.draw_polyline(line, ingredient.color, 2.0)
			canvas.draw_polyline(line, ingredient.color.lightened(0.5), 0.6)
		Ingredient.Form.POWDER:
			for i in 22:
				var y := top.y + fmod(time * 160.0 + i * 9.0, bottom.y - top.y)
				canvas.draw_rect(Rect2(Vector2(top.x + sin(i * 2.1) * 2.5, y), Vector2.ONE), ingredient.color)
		Ingredient.Form.GAS:
			var soft := Fx.light_texture()
			for i in 6:
				var y := top.y + fmod(time * 60.0 + i * 25.0, bottom.y - top.y)
				var p := Vector2(top.x + sin(time * 3.0 + i) * 3.0, y)
				canvas.draw_texture_rect(soft, Rect2(p - Vector2(7, 7), Vector2(14, 14)), false, Color(ingredient.color, 0.45))


func _draw_flask_glass() -> void:
	var b := FLASK_BODY
	var neck_left := b.get_center().x - NECK_WIDTH / 2.0
	var neck_right := neck_left + NECK_WIDTH
	var outline := PackedVector2Array([
		Vector2(neck_left, b.position.y - NECK_HEIGHT), Vector2(neck_left, b.position.y),
		Vector2(b.position.x, b.position.y + 10), Vector2(b.position.x, b.end.y - 4),
		Vector2(b.position.x + 4, b.end.y), Vector2(b.end.x - 4, b.end.y),
		Vector2(b.end.x, b.end.y - 4), Vector2(b.end.x, b.position.y + 10),
		Vector2(neck_right, b.position.y), Vector2(neck_right, b.position.y - NECK_HEIGHT),
	])
	canvas.draw_polyline(outline, Color(0.05, 0.06, 0.08), 4.0)
	canvas.draw_polyline(outline, GLASS, 2.0)
	# lip of the neck
	canvas.draw_rect(Rect2(neck_left - 3, b.position.y - NECK_HEIGHT - 3, NECK_WIDTH + 6, 3), GLASS)
	# reflections
	canvas.draw_line(Vector2(b.position.x + 5, b.position.y + 16), Vector2(b.position.x + 5, b.end.y - 10), Color(1, 1, 1, 0.3), 2.0)
	canvas.draw_line(Vector2(b.position.x + 10, b.position.y + 22), Vector2(b.position.x + 10, b.position.y + 50), Color(1, 1, 1, 0.15), 1.0)
	canvas.draw_line(Vector2(b.end.x - 6, b.position.y + 30), Vector2(b.end.x - 6, b.end.y - 30), Color(1, 1, 1, 0.08), 1.0)
	# measuring marks, every 25 mL
	var cap := _chamber().capacity
	var ml := 25.0
	while ml < cap:
		var y := b.end.y - ml / cap * b.size.y
		canvas.draw_line(Vector2(b.end.x - 10, y), Vector2(b.end.x - 2, y), Color(1, 1, 1, 0.35), 1.0)
		canvas.draw_string(UiTheme.SMALL_FONT, Vector2(b.end.x + 4, y + 3), str(int(ml)), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(1, 1, 1, 0.35))
		ml += 25.0


## Bubbles when hot, steam above the neck, frost on the glass when cold,
## and little arcs when the mixture holds charge.
func _draw_flask_effects() -> void:
	var chamber := _chamber()
	if chamber.is_empty():
		return
	var b := FLASK_BODY
	var surface := _surface_y()
	var temp := chamber.temperature
	var heat := clampf((temp - 30.0) / 80.0, 0.0, 1.0)
	var n := 3 + int(heat * 18.0)
	for i in n:
		var speed := 20.0 + 40.0 * heat
		var h := b.end.y - surface
		var y := b.end.y - fmod(time * speed + i * 37.0, maxf(h, 1.0))
		var x := b.position.x + 6 + fmod(i * 23.7, b.size.x - 12) + sin(time * 3.0 + i) * 1.5
		canvas.draw_arc(Vector2(x, y), 1.0 + (i % 3) * 0.5, 0, TAU, 8, Color(1, 1, 1, 0.35), 1.0)
	if temp > 60.0:
		var soft := Fx.light_texture()
		for i in 5:
			var k := fmod(time * 0.6 + i * 0.2, 1.0)
			var p := Vector2(b.get_center().x + sin(time + i * 2.0) * 6.0 * k, b.position.y - NECK_HEIGHT - 6 - k * 50.0)
			canvas.draw_texture_rect(soft, Rect2(p - Vector2(10, 10) * (0.5 + k), Vector2(20, 20) * (0.5 + k)), false, Color(0.9, 0.9, 0.95, 0.25 * (1.0 - k) * heat))
	if temp < 0.0:
		var cold := clampf(-temp / 20.0, 0.2, 1.0)
		for i in 40:
			var p := Vector2(b.position.x + fmod(i * 17.3, b.size.x), b.position.y + fmod(i * 29.1, b.size.y))
			canvas.draw_rect(Rect2(p, Vector2(1, 1)), Color(0.9, 0.97, 1.0, 0.7 * cold))
		canvas.draw_rect(b, Color(0.8, 0.92, 1.0, 0.12 * cold))
	if chamber.charge > 3.0:
		var strength := clampf(chamber.charge / 50.0, 0.2, 1.0)
		for k in 2:
			var pts := PackedVector2Array()
			var y := surface + randf_range(5, maxf(b.end.y - surface - 5, 6))
			var x := b.position.x + 4
			while x < b.end.x - 4:
				pts.append(Vector2(x, y + randf_range(-3, 3)))
				x += 6.0
			canvas.draw_polyline(pts, Color(0.75, 0.85, 1.0, 0.8 * strength), 1.0)


## Dials for the mixture's physical properties.
func _draw_gauges() -> void:
	var chamber := _chamber()
	var f := UiTheme.SMALL_FONT
	var origin := Vector2(400, 222)
	var rows := [
		["TEMP", Heat.format(chamber.temperature), clampf((chamber.temperature + 20.0) / 220.0, 0.0, 1.0), Color(1.0, 0.45, 0.2)],
		["PH", "%.1f" % chamber.ph, chamber.ph / 14.0, Color(0.5, 0.9, 0.4)],
		["CHARGE", str(roundi(chamber.charge)), chamber.charge / 100.0, Color(0.7, 0.8, 1.0)],
		["MANA", "%.1f" % chamber.mana, clampf(chamber.mana / 6.0, 0.0, 1.0), Color(0.75, 0.5, 1.0)],
	]
	for i in rows.size():
		var y := origin.y + i * 15
		canvas.draw_string(f, Vector2(origin.x, y + 6), rows[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.75, 0.62, 0.45))
		var bar := Rect2(origin.x + 46, y, 100, 6)
		canvas.draw_rect(bar.grow(1), Color(0.03, 0.02, 0.03))
		canvas.draw_rect(Rect2(bar.position, Vector2(bar.size.x * rows[i][2], bar.size.y)), rows[i][3])
		canvas.draw_rect(Rect2(bar.position, Vector2(bar.size.x * rows[i][2], 1)), rows[i][3].lightened(0.4))
		canvas.draw_string(f, Vector2(bar.end.x + 6, y + 6), rows[i][1], HORIZONTAL_ALIGNMENT_LEFT, -1, 8, UiTheme.INK)


## Draws a bottle with its fill level. `tilt` is in radians, for the held bottle.
func _draw_bottle(rect: Rect2, ingredient: Ingredient, tilt: float) -> void:
	var lift := -4.0 if ingredient == hovered and tilt == 0.0 else 0.0
	canvas.draw_set_transform(rect.get_center() + Vector2(0, lift), tilt)
	var body := Rect2(-rect.size / 2.0 + Vector2(0, 8), rect.size - Vector2(0, 8))
	var level := clampf(inventory.volume_of(ingredient) / BOTTLE_FULL_ML, 0.0, 1.0)
	var c := ingredient.color
	# shadow on the table
	if tilt == 0.0:
		canvas.draw_rect(Rect2(body.position.x + 2, body.end.y - lift, body.size.x, 2), Color(0, 0, 0, 0.35))
	canvas.draw_rect(body.grow(1), Color(0.04, 0.04, 0.06))
	canvas.draw_rect(body, Color(0.08, 0.1, 0.12, 0.85))
	var fill := Rect2(body.position.x + 1, body.end.y - (body.size.y - 2) * level - 1, body.size.x - 2, (body.size.y - 2) * level)
	match ingredient.form:
		Ingredient.Form.POWDER:
			canvas.draw_rect(fill, c.darkened(0.3))
			for k in int(fill.size.y * 3):
				var p := fill.position + Vector2(fmod(k * 7.3, fill.size.x), fmod(k * 3.7, maxf(fill.size.y, 1.0)))
				canvas.draw_rect(Rect2(p, Vector2.ONE), c.lightened(0.2))
		Ingredient.Form.GAS:
			var pulse := 0.5 + 0.2 * sin(time * 2.0 + c.r * 9.0)
			canvas.draw_rect(Rect2(body.position + Vector2.ONE, body.size - Vector2(2, 2)), Color(c, pulse * level + 0.1))
		_:
			canvas.draw_rect(fill, c)
			canvas.draw_rect(Rect2(fill.position, Vector2(fill.size.x, 1)), c.lightened(0.4))
	# label
	canvas.draw_rect(Rect2(body.position.x + 2, body.position.y + body.size.y * 0.35, body.size.x - 4, 7), Color(0.85, 0.78, 0.6))
	canvas.draw_string(UiTheme.SMALL_FONT, Vector2(body.position.x + 2, body.position.y + body.size.y * 0.35 + 6), ingredient.display_name.substr(0, 2).to_upper(), HORIZONTAL_ALIGNMENT_CENTER, body.size.x - 4, 8, Color(0.25, 0.12, 0.06))
	# glass shine, neck and cork
	canvas.draw_rect(Rect2(body.position.x + 2, body.position.y + 2, 1, body.size.y - 5), Color(1, 1, 1, 0.35))
	canvas.draw_rect(Rect2(-3, -rect.size.y / 2.0 + 2, 6, 6), Color(0.85, 0.92, 1.0, 0.5))
	canvas.draw_rect(Rect2(-3, -rect.size.y / 2.0, 6, 3), Color(0.55, 0.38, 0.22))
	if ingredient == hovered and tilt == 0.0:
		canvas.draw_rect(body.grow(2), UiTheme.GOLD, false, 1.0)
	canvas.draw_set_transform(Vector2.ZERO)
