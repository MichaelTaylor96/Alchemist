class_name Flask
extends Resource
## A container that holds a mix of ingredients, measured in whole units.
## Any forms can be mixed in the same flask.

## The most units this flask can hold.
@export var capacity: int = 5
## Which ingredients are inside, and how many units of each.
@export var contents: Dictionary[Ingredient, int] = {}


## Total units currently inside.
func total() -> int:
	var sum := 0
	for units in contents.values():
		sum += units
	return sum


func free_space() -> int:
	return capacity - total()


func is_empty() -> bool:
	return contents.is_empty()


## Pours up to `units` of an ingredient in. Returns how many actually fit.
func add(ingredient: Ingredient, units: int) -> int:
	var added := mini(units, free_space())
	if added > 0:
		contents[ingredient] = contents.get(ingredient, 0) + added
		emit_changed()
	return added


func clear() -> void:
	contents.clear()
	emit_changed()
