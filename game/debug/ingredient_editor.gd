class_name IngredientEditor
extends PanelContainer
## The sandbox's ingredient editor, opened from the F4 panel. Pick an
## ingredient and change its properties and rules while the game runs.
##
## Edits change the ingredient itself, which every flask, spill and cloud
## shares, so they take effect at once everywhere. Nothing is written to disk
## until you press Save, and Save only works when the game was started from
## the Godot editor. Revert throws away unsaved edits by reloading the file.
##
## The fields are built from each script's @export variables, so a new
## trigger or effect type shows up here without changing this file.

const TRIGGER_FOLDER := "res://game/alchemy/triggers/"
const EFFECT_FOLDER := "res://game/alchemy/effects/"
## Ingredient fields not worth editing here.
const SKIPPED := ["description", "icon", "rules"]

## Field labels that capitalize() gets wrong.
const LABELS := {"ph": "pH", "mana_per_ml": "Mana per mL", "per_ml": "Per mL",
		"heat_per_ml": "Heat per mL", "health_per_ml": "Health per mL", "push_per_ml": "Push per mL",
		"seconds_per_ml": "Seconds per mL", "radius_per_root_ml": "Radius per √mL"}

## Set by SandboxPanel.
var ingredients: Array[Ingredient] = []

var _picker: OptionButton
var _fields: VBoxContainer
var _status: Label
## Type name -> script, for the trigger and effect pickers.
var _trigger_types: Dictionary[String, Script] = {}
var _effect_types: Dictionary[String, Script] = {}


func _ready() -> void:
	_trigger_types = _scripts_in(TRIGGER_FOLDER, "trigger.gd")
	_effect_types = _scripts_in(EFFECT_FOLDER, "effect.gd")
	_build()


## The ingredient being edited, or null.
func current() -> Ingredient:
	if ingredients.is_empty() or _picker.selected < 0:
		return null
	return ingredients[_picker.selected]


func select(ingredient: Ingredient) -> void:
	var index := ingredients.find(ingredient)
	if index >= 0:
		_picker.selected = index
		refresh()


## Rebuilds the fields for the current ingredient.
func refresh() -> void:
	for child in _fields.get_children():
		child.queue_free()
	var ingredient := current()
	if ingredient == null:
		return
	_edit_object(ingredient, _fields)
	_heading(_fields, "Rules")
	for i in ingredient.rules.size():
		_edit_rule(ingredient, i)
	_button(_fields, "+ Add rule", func() -> void:
		add_rule(ingredient)
		refresh())


## Adds a rule that does nothing yet: heated above 50 °C, +40 heat.
func add_rule(ingredient: Ingredient) -> Rule:
	var rule := Rule.new()
	rule.trigger = PropertyTrigger.new()
	rule.effect = ChangePropertyEffect.new()
	ingredient.rules.append(rule)
	return rule


## Writes the ingredient to its file. Only from the Godot editor.
func save(ingredient: Ingredient) -> bool:
	if not OS.has_feature("editor"):
		_status.text = "Save only works when running from the Godot editor."
		return false
	var error := ResourceSaver.save(ingredient, ingredient.resource_path)
	_status.text = "Saved %s." % ingredient.resource_path.get_file() if error == OK else "Save failed (error %d)." % error
	if error == OK:
		EventLog.add("Sandbox: saved %s" % ingredient.display_name)
	return error == OK


## Throws away unsaved edits by copying the file's version back in. The
## ingredient object stays the same, so mixtures that hold it keep working.
static func revert(ingredient: Ingredient) -> void:
	var saved: Ingredient = ResourceLoader.load(ingredient.resource_path, "", ResourceLoader.CACHE_MODE_IGNORE_DEEP)
	if saved == null:
		return
	for property in ingredient.get_property_list():
		if property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			ingredient.set(property.name, saved.get(property.name))


# --- Building fields ---

func _edit_rule(ingredient: Ingredient, index: int) -> void:
	var rule: Rule = ingredient.rules[index]
	var frame := PanelContainer.new()
	var lighter := StyleBoxFlat.new()
	lighter.bg_color = Color(0.16, 0.16, 0.2)
	lighter.set_content_margin_all(3)
	frame.add_theme_stylebox_override("panel", lighter)
	_fields.add_child(frame)
	var box := VBoxContainer.new()
	frame.add_child(box)
	var top := HBoxContainer.new()
	box.add_child(top)
	var title := Label.new()
	title.text = "Rule %d" % (index + 1)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	_button(top, "Remove", func() -> void:
		ingredient.rules.remove_at(index)
		refresh())
	_type_picker(box, "When", rule, "trigger", _trigger_types)
	_edit_object(rule.trigger, box)
	_type_picker(box, "Do", rule, "effect", _effect_types)
	_edit_object(rule.effect, box)
	_edit_object(rule, box)


## A picker for the type of a rule's trigger or effect. Picking another type
## replaces it with a fresh one of that type.
func _type_picker(box: Container, label: String, rule: Rule, field: String, types: Dictionary[String, Script]) -> void:
	var row := _row(box, label)
	var picker := OptionButton.new()
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var names := types.keys()
	var now: Object = rule.get(field)
	for i in names.size():
		picker.add_item(names[i])
		if now and now.get_script() == types[names[i]]:
			picker.selected = i
	picker.item_selected.connect(func(i: int) -> void:
		rule.set(field, types[names[i]].new())
		refresh())
	row.add_child(picker)


## A field for each of the object's @export variables that can be edited here.
func _edit_object(object: Object, box: Container) -> void:
	if object == null:
		return
	for property in object.get_property_list():
		if not (property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE) or not (property.usage & PROPERTY_USAGE_EDITOR):
			continue
		if property.name in SKIPPED or property.type == TYPE_OBJECT or property.type == TYPE_ARRAY:
			continue
		var field := _field_for(object, property)
		if field:
			_row(box, LABELS.get(property.name, property.name.capitalize())).add_child(field)


func _field_for(object: Object, property: Dictionary) -> Control:
	var name: String = property.name
	var value: Variant = object.get(name)
	match property.type:
		TYPE_FLOAT:
			var spin := SpinBox.new()
			spin.min_value = -100000.0
			spin.max_value = 100000.0
			spin.step = 0.01
			if property.hint == PROPERTY_HINT_RANGE:
				var parts: PackedStringArray = property.hint_string.split(",")
				spin.min_value = float(parts[0])
				spin.max_value = float(parts[1])
			spin.value = value
			spin.value_changed.connect(func(v: float) -> void: object.set(name, v))
			return _grow(spin)
		TYPE_INT:
			if property.hint == PROPERTY_HINT_ENUM:
				var picker := OptionButton.new()
				for item: String in property.hint_string.split(","):
					var bits := item.split(":")
					picker.add_item(bits[0].capitalize(), int(bits[1]) if bits.size() > 1 else picker.item_count)
				picker.select(picker.get_item_index(value))
				picker.item_selected.connect(func(i: int) -> void: object.set(name, picker.get_item_id(i)))
				return _grow(picker)
			var spin := SpinBox.new()
			spin.min_value = -100000
			spin.max_value = 100000
			spin.value = value
			spin.value_changed.connect(func(v: float) -> void: object.set(name, int(v)))
			return _grow(spin)
		TYPE_BOOL:
			var check := Button.new()
			check.toggle_mode = true
			check.focus_mode = Control.FOCUS_NONE
			check.button_pressed = value
			check.text = "Yes" if value else "No"
			check.toggled.connect(func(on: bool) -> void:
				object.set(name, on)
				check.text = "Yes" if on else "No")
			return check
		TYPE_STRING:
			var line := LineEdit.new()
			line.text = value
			line.text_changed.connect(func(text: String) -> void: object.set(name, text))
			return _grow(line)
		TYPE_COLOR:
			var color := ColorPickerButton.new()
			color.color = value
			color.custom_minimum_size = Vector2(40, 14)
			color.color_changed.connect(func(c: Color) -> void: object.set(name, c))
			return color
	return null


func _build() -> void:
	anchor_bottom = 1.0
	offset_right = 230.0
	offset_top = 22.0
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = SandboxPanel.make_theme()
	var outer := VBoxContainer.new()
	add_child(outer)
	_heading(outer, "Ingredients")
	_picker = OptionButton.new()
	for ingredient in ingredients:
		_picker.add_item(ingredient.display_name)
	_picker.item_selected.connect(func(_i: int) -> void: refresh())
	outer.add_child(_picker)
	var buttons := HBoxContainer.new()
	outer.add_child(buttons)
	_button(buttons, "Save", func() -> void:
		if current():
			save(current()))
	_button(buttons, "Revert", func() -> void:
		if current():
			revert(current())
			_status.text = "Reverted to the saved file."
			refresh())
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	outer.add_child(_status)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(scroll)
	_fields = VBoxContainer.new()
	_fields.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_fields)
	refresh()


func _row(box: Container, label: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	var text := Label.new()
	text.text = label
	text.custom_minimum_size.x = 80
	text.clip_text = true
	row.add_child(text)
	box.add_child(row)
	return row


func _grow(control: Control) -> Control:
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if control is SpinBox:
		control.select_all_on_focus = true
	return control


func _heading(box: Container, text: String) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.5))
	box.add_child(label)


func _button(box: Container, text: String, pressed: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(pressed)
	box.add_child(button)
	return button


## Every concrete script in a folder, by readable name, skipping the base
## class file.
static func _scripts_in(folder: String, base_file: String) -> Dictionary[String, Script]:
	var found: Dictionary[String, Script] = {}
	var dir := DirAccess.open(folder)
	if dir == null:
		return found
	var files := dir.get_files()
	files.sort()
	for file in files:
		file = file.trim_suffix(".remap")
		if file.ends_with(".gd") and file != base_file:
			var script := load(folder + file) as Script
			if script and not script.is_abstract():
				found[file.get_basename().capitalize()] = script
	return found
