extends CanvasLayer
## Lists the player's pouch and flasks in the corner of the screen.
## Press F1 (the toggle_debug action) to show or hide it.

## The inventory to display, picked in the Inspector.
@export var inventory: Inventory

@onready var label: Label = $Label


func _ready() -> void:
	inventory.changed.connect(_refresh)
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_debug"):
		visible = not visible


func _refresh() -> void:
	var lines: PackedStringArray = ["Pouch"]
	if inventory.ingredients.is_empty():
		lines.append("  (empty)")
	for ingredient in inventory.ingredients:
		lines.append("  %s (%s) x%d" % [ingredient.display_name, ingredient.form_name(), inventory.ingredients[ingredient]])
	lines.append("Flasks")
	for i in inventory.flasks.size():
		lines.append("  %d: %s" % [i + 1, _describe(inventory.flasks[i])])
	label.text = "\n".join(lines)


func _describe(flask: Flask) -> String:
	if flask.is_empty():
		return "empty (0/%d)" % flask.capacity
	var parts: PackedStringArray = []
	for ingredient in flask.contents:
		parts.append("%s x%d" % [ingredient.display_name, flask.contents[ingredient]])
	return "%s (%d/%d)" % [", ".join(parts), flask.total(), flask.capacity]
