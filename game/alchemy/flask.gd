class_name Flask
extends Resource
## A container that holds a mix of ingredients, measured by volume in millilitres.
## Any forms can be mixed in the same flask.

## The most volume this flask can hold, in mL.
@export var capacity: float = 100.0
## Which ingredients are inside, and how many mL of each.
@export var contents: Dictionary[Ingredient, float] = {}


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


## Pours up to `volume` mL of an ingredient in. Returns how much actually fit.
func add(ingredient: Ingredient, volume: float) -> float:
	var added := minf(volume, free_space())
	if added > 0.0:
		contents[ingredient] = contents.get(ingredient, 0.0) + added
		emit_changed()
	return added


func clear() -> void:
	contents.clear()
	emit_changed()
