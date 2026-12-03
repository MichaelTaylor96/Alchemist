class_name Inventory
extends Node
## What the player carries: a pouch of ingredients and some flasks.
## All amounts are volumes in millilitres.

## Emitted whenever the pouch or a flask changes.
signal changed

## Below this many mL, an ingredient counts as used up. Keeps tiny leftovers
## from floating-point rounding out of the pouch.
const EMPTY_THRESHOLD := 0.01

## The pouch's contents when the game starts, in mL, set in the Inspector.
@export var starting_ingredients: Dictionary[Ingredient, float] = {}
@export var flask_count: int = 3
## Capacity of each flask, in mL.
@export var flask_capacity: float = 100.0

## Ingredient -> mL currently in the pouch.
var ingredients: Dictionary[Ingredient, float] = {}
var flasks: Array[Flask] = []


func _ready() -> void:
	ingredients = starting_ingredients.duplicate()
	for i in flask_count:
		var flask := Flask.new()
		flask.capacity = flask_capacity
		flask.changed.connect(changed.emit)
		flasks.append(flask)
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
