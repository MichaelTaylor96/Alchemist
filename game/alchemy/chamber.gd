class_name Chamber
extends Resource
## One compartment of a vessel. Holds a mix of ingredients, by volume in mL.
## Any forms can be mixed in the same chamber.

## The most volume this chamber can hold, in mL.
@export var capacity: float = 100.0
## Which ingredients are inside, and how many mL of each.
@export var contents: Dictionary[Ingredient, float] = {}
## How hot the contents are, in °C.
@export var temperature: float = Heat.AMBIENT


## Total volume currently inside, in mL.
func total() -> float:
	var sum := 0.0
	for volume in contents.values():
		sum += volume
	return sum


func free_space() -> float:
	return maxf(capacity - total(), 0.0)


func is_empty() -> bool:
	return contents.is_empty()


## How much heat it takes to warm everything inside by 1 °C. See Heat.
func heat_capacity() -> float:
	var sum := 0.0
	for ingredient in contents:
		sum += contents[ingredient] * ingredient.heat_capacity
	return sum


## How many mL of an ingredient are inside.
func volume_of(ingredient: Ingredient) -> float:
	return contents.get(ingredient, 0.0)


## Takes up to `volume` mL of one ingredient out, such as when a reaction
## uses it up. Returns how much was removed.
func remove(ingredient: Ingredient, volume: float) -> float:
	var removed := minf(volume, volume_of(ingredient))
	if removed <= 0.0:
		return 0.0
	contents[ingredient] -= removed
	if contents[ingredient] < 0.01:
		contents.erase(ingredient)
	if contents.is_empty():
		temperature = Heat.AMBIENT
	emit_changed()
	return removed


## Pours up to `volume` mL of an ingredient in. Returns how much actually fit.
## What's poured in is at `at_temperature`, and the chamber's temperature
## becomes the mix of the two.
func add(ingredient: Ingredient, volume: float, at_temperature := Heat.AMBIENT) -> float:
	var added := minf(volume, free_space())
	if added > 0.0:
		var old_capacity := heat_capacity()
		var new_capacity := added * ingredient.heat_capacity
		if old_capacity + new_capacity > 0.0:
			temperature = (temperature * old_capacity + at_temperature * new_capacity) / (old_capacity + new_capacity)
		contents[ingredient] = contents.get(ingredient, 0.0) + added
		emit_changed()
	return added


## Adds heat to the contents, or removes it if `heat` is negative.
## Does nothing to an empty chamber.
func add_heat(heat: float) -> void:
	var capacity_now := heat_capacity()
	if capacity_now > 0.0:
		temperature += heat / capacity_now


## Removes up to `volume` mL, taking the same share of every ingredient, the
## way a real mix pours out. Returns what was removed, {Ingredient: mL}.
func take(volume: float) -> Dictionary[Ingredient, float]:
	var taken: Dictionary[Ingredient, float] = {}
	var sum := total()
	if sum <= 0.0 or volume <= 0.0:
		return taken
	var share := minf(volume / sum, 1.0)
	for ingredient in contents.keys():
		var amount: float = contents[ingredient] * share
		taken[ingredient] = amount
		contents[ingredient] -= amount
		if contents[ingredient] < 0.01:
			contents.erase(ingredient)
	if contents.is_empty():
		temperature = Heat.AMBIENT
	emit_changed()
	return taken


func clear() -> void:
	contents.clear()
	temperature = Heat.AMBIENT
	emit_changed()


## The ingredients' colors averaged by volume. Transparent when empty.
func mixed_color() -> Color:
	var sum := total()
	var color := Color(0, 0, 0, 0)
	if sum <= 0.0:
		return color
	for ingredient in contents:
		color += ingredient.color * (contents[ingredient] / sum)
	return color
