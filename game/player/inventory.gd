class_name Inventory
extends Node
## What the player carries: a pouch of ingredients and some flasks.

## Emitted whenever the pouch or a flask changes.
signal changed

## The pouch's contents when the game starts, set in the Inspector.
@export var starting_ingredients: Dictionary[Ingredient, int] = {}
@export var flask_count: int = 3
@export var flask_capacity: int = 5

## Ingredient -> units currently in the pouch.
var ingredients: Dictionary[Ingredient, int] = {}
var flasks: Array[Flask] = []


func _ready() -> void:
	ingredients = starting_ingredients.duplicate()
	for i in flask_count:
		var flask := Flask.new()
		flask.capacity = flask_capacity
		flask.changed.connect(changed.emit)
		flasks.append(flask)
	changed.emit()


func count(ingredient: Ingredient) -> int:
	return ingredients.get(ingredient, 0)


func add_ingredient(ingredient: Ingredient, units: int) -> void:
	ingredients[ingredient] = count(ingredient) + units
	changed.emit()


## Removes units from the pouch. Returns false, and changes nothing,
## if there aren't enough.
func take_ingredient(ingredient: Ingredient, units: int) -> bool:
	var have := count(ingredient)
	if have < units:
		return false
	if have == units:
		ingredients.erase(ingredient)
	else:
		ingredients[ingredient] = have - units
	changed.emit()
	return true
