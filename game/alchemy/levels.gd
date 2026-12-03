class_name Levels
extends RefCounted
## A snapshot of a mixture's dials (see Property), carried along with
## ingredients when they're poured, thrown, spilled or swallowed, so they
## arrive as hot, as acidic and as charged as they left.

var temperature := Heat.AMBIENT
var ph := Property.NEUTRAL_PH
var charge := 0.0
var mana := 0.0


## The dials of a fresh ingredient, straight from the pouch.
static func of_ingredient(ingredient: Ingredient) -> Levels:
	var levels := Levels.new()
	levels.ph = ingredient.ph
	levels.mana = ingredient.mana
	return levels


## Room-temperature, neutral, uncharged, no mana.
static func neutral() -> Levels:
	return Levels.new()


## Fresh dials at a given temperature, in °C.
static func at(celsius: float) -> Levels:
	var levels := Levels.new()
	levels.temperature = celsius
	return levels
