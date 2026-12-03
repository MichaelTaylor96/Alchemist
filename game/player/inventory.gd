class_name Inventory
extends Node
## What the player carries: a pouch of ingredients and some vessels to hold mixes.
## All amounts are volumes in millilitres.

## Emitted whenever the pouch or a vessel changes.
signal changed

## Below this many mL, an ingredient counts as used up. Keeps tiny leftovers
## from floating-point rounding out of the pouch.
const EMPTY_THRESHOLD := 0.01

## The pouch's contents when the game starts, in mL, set in the Inspector.
@export var starting_ingredients: Dictionary[Ingredient, float] = {}
## The player starts with this many empty flasks.
@export var flask_count: int = 3
## Capacity of each starting flask, in mL.
@export var flask_capacity: float = 100.0

## Ingredient -> mL currently in the pouch.
var ingredients: Dictionary[Ingredient, float] = {}
var vessels: Array[Vessel] = []


func _ready() -> void:
	add_to_group("hosts")
	reset()


## Puts the pouch and vessels back to how they start. Also used by the F2
## debug key.
func reset() -> void:
	ingredients = starting_ingredients.duplicate()
	vessels.clear()
	for i in flask_count:
		var flask := Vessel.create(Vessel.Kind.FLASK, flask_capacity)
		flask.changed.connect(changed.emit)
		vessels.append(flask)
	changed.emit()


## Fills the pouch back up to its starting amounts, leaving the vessels alone.
func refill() -> void:
	ingredients = starting_ingredients.duplicate()
	changed.emit()


## Adds one empty flask, such as one found in the world.
func add_flask() -> void:
	var flask := Vessel.create(Vessel.Kind.FLASK, flask_capacity)
	flask.changed.connect(changed.emit)
	vessels.append(flask)
	changed.emit()


## Tops the flasks back up to the starting count with empty ones, as when
## resting at a camp. Flasks you still carry keep what's in them.
func restock_flasks() -> void:
	while vessels.size() < flask_count:
		add_flask()


## Takes a vessel away for good, for example when it's thrown.
func remove_vessel(vessel: Vessel) -> void:
	vessels.erase(vessel)
	vessel.changed.disconnect(changed.emit)
	changed.emit()


## How many mL of an ingredient are in the pouch.
func volume_of(ingredient: Ingredient) -> float:
	return ingredients.get(ingredient, 0.0)


func add_ingredient(ingredient: Ingredient, volume: float) -> void:
	ingredients[ingredient] = volume_of(ingredient) + volume
	changed.emit()


## Removes a volume from the pouch. Returns false, and changes nothing,
## if there isn't enough.
func take_ingredient(ingredient: Ingredient, volume: float) -> bool:
	var have := volume_of(ingredient)
	if have + EMPTY_THRESHOLD < volume:
		return false
	var left := have - volume
	if left < EMPTY_THRESHOLD:
		ingredients.erase(ingredient)
	else:
		ingredients[ingredient] = left
	changed.emit()
	return true


## Moves up to `volume` mL of an ingredient from the pouch into a chamber.
## Returns how much actually moved, which is limited by what's in the pouch
## and how much room is left in the chamber.
func pour(ingredient: Ingredient, chamber: Chamber, volume: float) -> float:
	var amount := minf(volume, minf(volume_of(ingredient), chamber.free_space()))
	if amount <= 0.0:
		return 0.0
	take_ingredient(ingredient, amount)
	chamber.add(ingredient, amount)
	return amount


## Puts everything in a vessel back into the pouch. Unrealistic, but handy
## while prototyping.
func empty_vessel(vessel: Vessel) -> void:
	for chamber in vessel.chambers:
		for ingredient in chamber.contents:
			add_ingredient(ingredient, chamber.contents[ingredient])
		chamber.clear()


# --- Host -------------------------------------------------------------------
# The vessels you carry are a host too, so a flask warms up slowly if you
# stand by a fire. The pouch isn't: its ingredients stay at room temperature.

## Carried vessels take on the air's temperature slowly.
var heat_coupling := 0.02


func host_chambers() -> Array[Chamber]:
	var list: Array[Chamber] = []
	for vessel in vessels:
		list.append_array(vessel.chambers)
	return list


func host_position() -> Vector2:
	return get_parent().global_position


## Breaks the vessel holding `chamber`, because something exploded inside it.
## Everything in it lands at your feet, aggravated.
func shatter_chamber(chamber: Chamber) -> void:
	for vessel in vessels:
		if chamber in vessel.chambers:
			_break(vessel, "%s burst in your hands!" % vessel.kind_name())
			return


## A carried vessel hotter than this cracks and spills, in °C.
const CRACK_TEMPERATURE := 300.0
## How strongly carried vessels trade heat with your body each tick.
const BODY_COUPLING := 0.02


## Called by Reactions every tick. Carried vessels share heat with your body,
## so a burning flask warms you up, and one that gets too hot cracks.
func react_tick(_grid: WorldGrid, _tick: float) -> void:
	var creature: Creature = get_parent().get_node_or_null("Creature")
	for vessel: Vessel in vessels.duplicate():
		if vessel.temperature() > CRACK_TEMPERATURE:
			_break(vessel, "%s cracked from the heat!" % vessel.kind_name())
			continue
		if creature == null:
			continue
		for chamber in vessel.chambers:
			var chamber_capacity := chamber.heat_capacity()
			if chamber_capacity <= 0.0:
				continue
			var even := (chamber.temperature * chamber_capacity + creature.body_temperature * Creature.BODY_HEAT_CAPACITY) \
					/ (chamber_capacity + Creature.BODY_HEAT_CAPACITY)
			var change := (even - chamber.temperature) * BODY_COUPLING
			chamber.temperature += change
			creature.add_body_heat(-change * chamber_capacity)


## Takes a vessel out of the inventory and spills everything in it at your
## feet, aggravated.
func _break(vessel: Vessel, message: String) -> void:
	remove_vessel(vessel)
	var levels := vessel.levels()
	var contents := vessel.take(vessel.total())
	EventLog.add(message)
	var spills: Spills = get_tree().get_first_node_in_group("spills")
	var reactions: Reactions = get_tree().get_first_node_in_group("reactions")
	if spills and not contents.is_empty():
		for host in spills.add(host_position(), contents, 1.8, levels):
			if reactions:
				reactions.notify(host, &"aggravated")
