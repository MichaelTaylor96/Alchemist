class_name TransformEffect
extends Effect
## Turns the used mL into a different ingredient, in the same place, like ice
## melting into water. It can also give off or soak up heat as it changes.

## The ingredient file it turns into. This is a file path rather than a picked
## ingredient because ingredients often turn into each other (Rime Dust melts
## into Brine, Brine freezes into Rime Dust), and Godot can't load two files
## that each contain the other.
@export_file("*.tres") var into_path: String
## mL of the new ingredient per mL used.
@export var ratio: float = 1.0
## Heat given off per mL changed. Negative soaks heat up, like melting ice.
@export var heat_per_ml: float = 0.0


func into() -> Ingredient:
	return load(into_path) if into_path else null


func apply(context: RuleContext, _ingredient: Ingredient, volume: float) -> void:
	var result := into()
	if result:
		context.chamber.add(result, volume * ratio, context.chamber.temperature)
	if heat_per_ml != 0.0:
		context.chamber.add_heat(heat_per_ml * volume)


func describe(_volume: float) -> String:
	var result := into()
	return "became %s" % (result.display_name if result else "nothing")
