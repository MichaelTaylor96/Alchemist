class_name Vessel
extends Resource
## Anything that holds ingredients: a flask today, and later things like
## atomizers or squirt bottles that can be used without being used up.
## (Godot already has a node called Container, hence "vessel".)
##
## A vessel is made of one or more chambers. Every vessel has a single chamber
## for now. Modifications such as dividers and fuses will add more later.

## The kinds of vessel. Only flasks exist so far.
enum Kind { FLASK }

@export var kind: Kind = Kind.FLASK
@export var chambers: Array[Chamber] = []


## Makes a vessel with one empty chamber of the given capacity in mL.
static func create(vessel_kind: Kind, capacity: float) -> Vessel:
	var vessel := Vessel.new()
	vessel.kind = vessel_kind
	vessel.add_chamber(capacity)
	return vessel


## The kind as readable text, such as "Flask".
func kind_name() -> String:
	return Kind.keys()[kind].capitalize()


func add_chamber(capacity: float) -> Chamber:
	var chamber := Chamber.new()
	chamber.capacity = capacity
	# Any change inside a chamber counts as a change to the vessel.
	chamber.changed.connect(emit_changed)
	chambers.append(chamber)
	emit_changed()
	return chamber


## Total capacity of all chambers, in mL.
func capacity() -> float:
	var sum := 0.0
	for chamber in chambers:
		sum += chamber.capacity
	return sum


## Total volume in all chambers, in mL.
func total() -> float:
	var sum := 0.0
	for chamber in chambers:
		sum += chamber.total()
	return sum


func is_empty() -> bool:
	for chamber in chambers:
		if not chamber.is_empty():
			return false
	return true


## Removes up to `volume` mL from the vessel, from each chamber in proportion
## to how full it is. Returns what was removed, {Ingredient: mL}.
func take(volume: float) -> Dictionary[Ingredient, float]:
	var taken: Dictionary[Ingredient, float] = {}
	var sum := total()
	if sum <= 0.0:
		return taken
	for chamber in chambers:
		var part := chamber.take(volume * chamber.total() / sum)
		for ingredient in part:
			taken[ingredient] = taken.get(ingredient, 0.0) + part[ingredient]
	return taken


## The temperature of everything inside, averaged across chambers by heat
## capacity. Room temperature when empty.
func temperature() -> float:
	var heat := 0.0
	var capacity_sum := 0.0
	for chamber in chambers:
		heat += chamber.temperature * chamber.heat_capacity()
		capacity_sum += chamber.heat_capacity()
	return heat / capacity_sum if capacity_sum > 0.0 else Heat.AMBIENT


## The dials of everything inside, averaged across chambers (temperature by
## heat capacity, the rest by volume). Sent along with whatever is taken out.
func levels() -> Levels:
	var result := Levels.new()
	result.temperature = temperature()
	var sum := total()
	if sum <= 0.0:
		return result
	result.ph = 0.0
	for chamber in chambers:
		var share := chamber.total() / sum
		result.ph += chamber.ph * share
		result.charge += chamber.charge * share
		result.mana += chamber.mana * share
	return result


## The color of everything inside, averaged by volume. Transparent when empty.
func mixed_color() -> Color:
	var sum := total()
	var color := Color(0, 0, 0, 0)
	for chamber in chambers:
		if sum > 0.0:
			color += chamber.mixed_color() * (chamber.total() / sum)
	return color
