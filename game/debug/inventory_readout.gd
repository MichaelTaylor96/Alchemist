extends CanvasLayer
## Lists the player's pouch and vessels in the corner of the screen.
## Press F1 (the toggle_debug action) to show or hide it.
## F2 (debug_reset) restores the starting pouch and flasks and clears spills.

## The inventory to display, picked in the Inspector.
@export var inventory: Inventory
## Cleared by F2 along with the inventory.
@export var spills: Spills

@onready var label: Label = $Label


func _ready() -> void:
	inventory.changed.connect(_refresh)
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_debug"):
		visible = not visible
	elif event.is_action_pressed("debug_reset"):
		inventory.reset()
		if spills:
			spills.clear()
		EventLog.add("Debug: reset pouch, flasks and spills")


func _refresh() -> void:
	var lines: PackedStringArray = ["Pouch"]
	if inventory.ingredients.is_empty():
		lines.append("  (empty)")
	for ingredient in inventory.ingredients:
		lines.append("  %s (%s) %s" % [ingredient.display_name, ingredient.form_name(), Volume.format(inventory.ingredients[ingredient])])
	lines.append("Vessels")
	if inventory.vessels.is_empty():
		lines.append("  (none)")
	for i in inventory.vessels.size():
		var vessel := inventory.vessels[i]
		lines.append("  %d. %s: %s" % [i + 1, vessel.kind_name(), _describe(vessel)])
	label.text = "\n".join(lines)


func _describe(vessel: Vessel) -> String:
	if vessel.is_empty():
		return "empty (0 of %s)" % Volume.format(vessel.capacity())
	var parts: PackedStringArray = []
	for chamber in vessel.chambers:
		for ingredient in chamber.contents:
			parts.append("%s %s" % [ingredient.display_name, Volume.format(chamber.contents[ingredient])])
	return "%s (%s of %s)" % [", ".join(parts), Volume.format(vessel.total()), Volume.format(vessel.capacity())]
