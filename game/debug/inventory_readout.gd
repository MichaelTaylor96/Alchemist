extends CanvasLayer
## Lists the player's pouch and vessels in the corner of the screen.
## Press F1 (the toggle_debug action) to show or hide it.
## It also shows each vessel's temperature and the temperature where you stand.
## F2 (debug_reset) restores the starting pouch and flasks, clears spills and
## puts the world grid back to room temperature.

## The inventory to display, picked in the Inspector.
@export var inventory: Inventory
## Cleared by F2 along with the inventory.
@export var spills: Spills
## Read for the temperature where you stand, and reset by F2.
@export var grid: WorldGrid

## Temperatures change without the inventory changing, so the text is also
## refreshed this often, in seconds.
const REFRESH_INTERVAL := 0.25
var _since_refresh := 0.0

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
		if grid:
			grid.reset()
		EventLog.add("Debug: reset pouch, flasks, spills and heat")


func _process(delta: float) -> void:
	_since_refresh += delta
	if visible and _since_refresh >= REFRESH_INTERVAL:
		_refresh()


func _refresh() -> void:
	_since_refresh = 0.0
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
	if grid:
		var player: Node2D = inventory.get_parent()
		lines.append("Ground here: %s" % Heat.format(grid.temperature_at(player.global_position)))
	label.text = "\n".join(lines)


func _describe(vessel: Vessel) -> String:
	if vessel.is_empty():
		return "empty (0 of %s)" % Volume.format(vessel.capacity())
	var parts: PackedStringArray = []
	for chamber in vessel.chambers:
		for ingredient in chamber.contents:
			parts.append("%s %s" % [ingredient.display_name, Volume.format(chamber.contents[ingredient])])
	return "%s (%s of %s) %s" % [", ".join(parts), Volume.format(vessel.total()),
			Volume.format(vessel.capacity()), Heat.format(vessel.temperature())]
