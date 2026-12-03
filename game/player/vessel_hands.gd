class_name VesselHands
extends Node
## How the player uses vessels in the world: picking one with 1-3 and
## holding Q to drink from it. Pouring and throwing arrive in step 4b.

## Emitted when a different vessel is selected.
signal selection_changed(index: int)

@export var inventory: Inventory
## How fast you drink while Q is held, in mL per second.
@export var drink_rate: float = Volume.POUR_RATE

var selected_index := 0
## Everything swallowed during the current sip, so it's logged as one event
## when you let go instead of once per frame.
var _sip: Dictionary[Ingredient, float] = {}


func selected() -> Vessel:
	return inventory.vessels[selected_index] if selected_index < inventory.vessels.size() else null


func _unhandled_input(event: InputEvent) -> void:
	for i in 3:
		if event.is_action_pressed("select_vessel_%d" % (i + 1)) and i < inventory.vessels.size():
			_finish_sip()
			selected_index = i
			selection_changed.emit(i)


func _process(delta: float) -> void:
	var vessel := selected()
	if Input.is_action_pressed("drink") and vessel and not vessel.is_empty():
		var swallowed := vessel.take(drink_rate * delta)
		for ingredient in swallowed:
			_sip[ingredient] = _sip.get(ingredient, 0.0) + swallowed[ingredient]
	else:
		_finish_sip()


## Logs the sip that just ended, if there was one.
func _finish_sip() -> void:
	if _sip.is_empty():
		return
	var total := 0.0
	for volume in _sip.values():
		total += volume
	EventLog.add("Drank %s: %s" % [Volume.format(total), EventLog.describe(_sip)])
	_sip.clear()
