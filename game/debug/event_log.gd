extends Node
## A game-wide list of things that happened, like "Drank 40 mL ...".
## This script is an autoload (Project Settings > Globals), so any script can
## call EventLog.add("...") without needing a reference to it.
## Step 5 will turn these events into effects; for now they're only shown.

## Emitted for every new entry.
signal added(text: String)

## The most recent entries, oldest first.
var entries: PackedStringArray = []
const MAX_ENTRIES := 50


func add(text: String) -> void:
	entries.append(text)
	if entries.size() > MAX_ENTRIES:
		entries.remove_at(0)
	print(text)  # Also shows in Godot's Output panel.
	added.emit(text)


## Describes a set of ingredients, like "Ember Tincture 30 mL, Rime Dust 10 mL".
static func describe(amounts: Dictionary[Ingredient, float]) -> String:
	var parts: PackedStringArray = []
	for ingredient in amounts:
		parts.append("%s %s" % [ingredient.display_name, Volume.format(amounts[ingredient])])
	return ", ".join(parts)
