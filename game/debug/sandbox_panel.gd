class_name SandboxPanel
extends CanvasLayer
## A developer panel for setting up experiments. F4 shows or hides it.
##
## Tools act where you left-click in the level, while the panel is open:
## - Spawn: drops the chosen ingredient on the ground, fresh from the pouch.
## - Heat, Cold and Charge brushes: hold the button to paint onto the ground.
## - Place: puts down a brazier, ice block or test dummy.
## - Erase: removes the spill, cloud or placed prop under the mouse.
##
## A box beside the mouse always shows every dial of whatever is under it.
## "Edit ingredients…" opens the IngredientEditor on the left.
## P pauses and resumes (also while the panel is closed), the period key
## runs one reaction tick while paused, and the slider changes game speed.
## It runs even while the game is paused.

enum Tool { NONE, SPAWN, HEAT, COLD, CHARGE, PLACE, ERASE }

const TOOL_NAMES := ["None (play normally)", "Spawn ingredient", "Heat brush", "Cold brush",
		"Charge brush", "Place prop", "Erase"]
const PROPS := {
	"Brazier": "res://game/world/brazier.tscn",
	"Ice block": "res://game/world/ice_block.tscn",
	"Test dummy": "res://game/creatures/test_dummy.tscn",
}
const INGREDIENT_FOLDER := "res://data/ingredients/"
## Brushes paint a circle this wide, in pixels.
const BRUSH_RADIUS := 20.0
## Heat added to the brushed area per second (or removed, for cold).
const BRUSH_HEAT := 4000.0
## Charge added to each brushed cell per second.
const BRUSH_CHARGE := 300.0
## How close the mouse must be to erase something, beyond its own size.
const ERASE_REACH := 10.0
const INSPECT_INTERVAL := 0.15

@export var inventory: Inventory
@export var spills: Spills
@export var grid: WorldGrid
@export var reactions: Reactions
## Where placed props go. Defaults to the parent of this panel.
@export var level: Node2D

var tool := Tool.NONE
var _ingredients: Array[Ingredient] = []
var _painting := false
var _since_inspect := 0.0

var _panel: PanelContainer
var _tool_picker: OptionButton
var _ingredient_picker: OptionButton
var _volume: SpinBox
var _prop_picker: OptionButton
var _pause_button: Button
var _speed_label: Label
var _speed: HSlider
var _inspect: Label
var _tip: PanelContainer
## The ingredient editor, opened from the panel.
var editor: IngredientEditor


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 20
	if level == null:
		level = get_parent()
	_load_ingredients()
	_build()
	visible = false


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_sandbox"):
		visible = not visible
		_painting = false
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("sandbox_pause"):
		set_paused(not get_tree().paused)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("sandbox_step"):
		if get_tree().paused and reactions:
			reactions.tick()
		get_viewport().set_input_as_handled()
	elif visible and tool != Tool.NONE and event is InputEventMouseButton \
			and event.button_index == MOUSE_BUTTON_LEFT:
		# The panel takes the click, so you don't also throw a flask.
		get_viewport().set_input_as_handled()
		if event.pressed:
			_click(world_mouse())
		_painting = event.pressed


func _process(delta: float) -> void:
	if not visible:
		return
	if _painting:
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			# Brushes paint at the same rate whatever the game speed.
			_paint(world_mouse(), delta / maxf(Engine.time_scale, 0.01))
		else:
			_painting = false
	_since_inspect += delta
	if _since_inspect >= INSPECT_INTERVAL:
		_since_inspect = 0.0
		_inspect.text = describe_at(world_mouse())
		_tip.reset_size()
	# Beside the mouse, kept on screen and clear of the panel.
	var screen := get_viewport().get_visible_rect().size
	var mouse := get_viewport().get_mouse_position()
	_tip.visible = mouse.x < screen.x + _panel.offset_left \
			and not (editor.visible and mouse.x < editor.offset_right)
	var at := mouse + Vector2(10, 10)
	at.x = minf(at.x, screen.x + _panel.offset_left - _tip.size.x - 2.0)
	at.y = minf(at.y, screen.y - _tip.size.y - 2.0)
	_tip.position = at.max(Vector2.ZERO)


## The mouse position in level coordinates.
func world_mouse() -> Vector2:
	return get_viewport().get_canvas_transform().affine_inverse() * get_viewport().get_mouse_position()


func set_paused(paused: bool) -> void:
	get_tree().paused = paused
	_pause_button.text = "Resume (P)" if paused else "Pause (P)"
	EventLog.add("Sandbox: paused" if paused else "Sandbox: resumed")


# --- Tools ---

func _click(at: Vector2) -> void:
	match tool:
		Tool.SPAWN:
			spawn(at)
		Tool.PLACE:
			place(PROPS.keys()[_prop_picker.selected], at)
		Tool.ERASE:
			erase(at)


## Drops the chosen ingredient at `at`, fresh, at room temperature.
func spawn(at: Vector2) -> void:
	if _ingredients.is_empty():
		return
	var ingredient := _ingredients[_ingredient_picker.selected]
	var amounts: Dictionary[Ingredient, float] = {ingredient: _volume.value}
	spills.add(at, amounts)
	EventLog.add("Sandbox: spawned %s %s" % [Volume.format(_volume.value), ingredient.display_name])


## Puts a prop down at `at`. `prop` is a key of PROPS.
func place(prop: String, at: Vector2) -> Node2D:
	var node: Node2D = load(PROPS[prop]).instantiate()
	node.position = at
	level.add_child(node)
	node.add_to_group("sandbox_props")
	return node


## Removes every spill, cloud and placed prop under `at`. Props that were in
## the level from the start can be erased too, except the player.
func erase(at: Vector2) -> void:
	for host in spills.get_children():
		if host is Node2D and host.has_method("radius") \
				and host.global_position.distance_to(at) <= host.radius() + ERASE_REACH:
			host.queue_free()
	for node in level.get_children():
		if node is HeatSource or (node.get_node_or_null("Creature") and not node is Player):
			if node.global_position.distance_to(at) <= 12.0 + ERASE_REACH:
				node.queue_free()


func _paint(at: Vector2, delta: float) -> void:
	var cells := _cells_in_brush(at)
	if cells.is_empty():
		return
	for middle in cells:
		match tool:
			Tool.HEAT:
				grid.add_heat(middle, BRUSH_HEAT * delta / cells.size())
			Tool.COLD:
				grid.add_heat(middle, -BRUSH_HEAT * delta / cells.size())
			Tool.CHARGE:
				grid.add_charge(middle, BRUSH_CHARGE * delta)


func _cells_in_brush(at: Vector2) -> Array[Vector2]:
	var cells: Array[Vector2] = []
	var reach := ceili(BRUSH_RADIUS / grid.cell_size)
	var center := grid.cell_of(at)
	for y in range(-reach, reach + 1):
		for x in range(-reach, reach + 1):
			var cell := center + Vector2i(x, y)
			var middle := (Vector2(cell) + Vector2(0.5, 0.5)) * grid.cell_size
			if middle.distance_to(at) <= BRUSH_RADIUS and grid.is_open(cell):
				cells.append(middle)
	return cells


# --- Inspect ---

## Every dial of whatever is under `at`: a creature, a spill or cloud, or
## else the bare ground.
func describe_at(at: Vector2) -> String:
	var lines: PackedStringArray = []
	for creature: Creature in get_tree().get_nodes_in_group("creatures"):
		if creature.host_position().distance_to(at) <= 12.0:
			lines.append("%s: health %d, body %s" % [creature.display_name(), ceili(creature.health),
					Heat.format(creature.body_temperature)])
			for kind in creature.statuses:
				lines.append("  %s (%.1f s)" % [Status.name_of(kind), creature.statuses[kind]])
			if not creature.stomach.is_empty():
				lines.append("Stomach:")
				lines.append_array(describe_chamber(creature.stomach))
	for host in spills.get_children():
		if host is Node2D and host.has_method("radius") and not host.is_queued_for_deletion() \
				and host.global_position.distance_to(at) <= host.radius():
			lines.append("Cloud:" if host is GasCloud else "Spill:")
			lines.append_array(describe_chamber(host.chamber))
	lines.append("Ground: %s, %d charge" % [Heat.format(grid.temperature_at(at)), roundi(grid.charge_at(at))])
	return "\n".join(lines)


## The contents and every dial of a mixture, one per line.
static func describe_chamber(chamber: Chamber) -> PackedStringArray:
	var lines: PackedStringArray = []
	for ingredient in chamber.contents:
		lines.append("  %s %s (%d%%)" % [ingredient.display_name, Volume.format(chamber.contents[ingredient]),
				roundi(chamber.concentration(ingredient) * 100.0)])
	var dials: PackedStringArray = []
	for kind: Property.Kind in Property.Kind.values():
		dials.append(Property.format(kind, chamber.level(kind)))
	lines.append("  " + ", ".join(dials))
	return lines


# --- Building the panel ---

## The look shared by the sandbox panels: small text on a dark, solid box.
static func make_theme() -> Theme:
	var theme := Theme.new()
	theme.default_font_size = 9
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.09, 0.09, 0.11, 0.96)
	box.set_content_margin_all(4)
	theme.set_stylebox("panel", "PanelContainer", box)
	for state in ["normal", "hover", "pressed"]:
		var button := StyleBoxFlat.new()
		button.bg_color = {"normal": Color(0.2, 0.2, 0.26), "hover": Color(0.28, 0.28, 0.36),
				"pressed": Color(0.35, 0.3, 0.2)}[state]
		button.set_content_margin_all(3)
		button.set_corner_radius_all(2)
		theme.set_stylebox(state, "Button", button)
	return theme

func _load_ingredients() -> void:
	_ingredients.clear()
	var dir := DirAccess.open(INGREDIENT_FOLDER)
	if dir == null:
		return
	var files := dir.get_files()
	files.sort()
	for file in files:
		file = file.trim_suffix(".remap")
		if file.ends_with(".tres"):
			var ingredient := load(INGREDIENT_FOLDER + file) as Ingredient
			if ingredient:
				_ingredients.append(ingredient)


func _build() -> void:
	_panel = PanelContainer.new()
	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	_panel.anchor_bottom = 1.0
	_panel.offset_left = -190.0
	_panel.offset_top = 22.0  # Below the HUD health line.
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var small := SandboxPanel.make_theme()
	_panel.theme = small
	add_child(_panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_panel.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 3)
	scroll.add_child(box)

	_heading(box, "Sandbox (F4)")
	_tool_picker = _picker(box, TOOL_NAMES)
	_tool_picker.item_selected.connect(func(index: int) -> void: tool = index as Tool)

	_heading(box, "Spawn")
	var names: Array = _ingredients.map(func(ingredient: Ingredient) -> String: return ingredient.display_name)
	_ingredient_picker = _picker(box, names)
	_volume = SpinBox.new()
	_volume.min_value = 1.0
	_volume.max_value = 200.0
	_volume.step = 1.0
	_volume.value = 20.0
	_volume.suffix = "mL"
	box.add_child(_volume)

	_heading(box, "Place")
	_prop_picker = _picker(box, PROPS.keys())

	_heading(box, "Time")
	var row := HBoxContainer.new()
	box.add_child(row)
	_pause_button = _button(row, "Pause (P)", func() -> void: set_paused(not get_tree().paused))
	_button(row, "Step (.)", func() -> void:
		if get_tree().paused and reactions:
			reactions.tick())
	_speed_label = Label.new()
	box.add_child(_speed_label)
	_speed = HSlider.new()
	_speed.min_value = 0.25
	_speed.max_value = 2.0
	_speed.step = 0.25
	_speed.value = 1.0
	_speed.value_changed.connect(_set_speed)
	box.add_child(_speed)
	_set_speed(1.0)

	_heading(box, "Ingredients")
	_button(box, "Edit ingredients…", func() -> void: editor.visible = not editor.visible)

	_heading(box, "Reset")
	_button(box, "Refill pouch", func() -> void:
		inventory.refill()
		EventLog.add("Sandbox: refilled the pouch"))
	_button(box, "Clear spills and clouds", func() -> void:
		spills.clear()
		EventLog.add("Sandbox: cleared spills and clouds"))
	_button(box, "Reset heat and charge", func() -> void:
		grid.reset()
		EventLog.add("Sandbox: reset heat and charge"))
	_button(box, "Heal and reset creatures", func() -> void:
		for creature: Creature in get_tree().get_nodes_in_group("creatures"):
			creature.reset()
		EventLog.add("Sandbox: reset creatures"))

	editor = IngredientEditor.new()
	editor.ingredients = _ingredients
	editor.visible = false
	add_child(editor)

	# The inspect readout floats beside the mouse.
	_tip = PanelContainer.new()
	_tip.theme = small
	_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip.self_modulate = Color(1, 1, 1, 0.85)
	add_child(_tip)
	_inspect = Label.new()
	_inspect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip.add_child(_inspect)


func _set_speed(value: float) -> void:
	Engine.time_scale = value
	_speed_label.text = "Speed: %.2f×" % value


func _heading(box: Container, text: String) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.5))
	box.add_child(label)


func _picker(box: Container, items: Array) -> OptionButton:
	var picker := OptionButton.new()
	picker.fit_to_longest_item = false
	picker.clip_text = true
	for item in items:
		picker.add_item(item)
	box.add_child(picker)
	return picker


func _button(box: Container, text: String, pressed: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(pressed)
	box.add_child(button)
	return button
