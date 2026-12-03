class_name TransformEffect
extends Effect
## Turns the used mL into a different ingredient, in the same place, like ice
## melting into water. It can also give off or soak up heat as it changes.
## If the new ingredient is a different form, it moves: gas made in a spill
## rises into a cloud, and liquid or powder made in a cloud falls into a spill.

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
		var made: Dictionary[Ingredient, float] = {result: volume * ratio}
		var is_gas := result.form == Ingredient.Form.GAS
		# A gas made in a puddle rises into a cloud above it, and a liquid or
		# powder made in a cloud falls into a puddle below. In a flask or a
		# stomach everything stays together.
		if (context.host is Spill and is_gas) or (context.host is GasCloud and not is_gas):
			var spills: Spills = context.host.get_tree().get_first_node_in_group("spills")
			if spills:
				spills.add(context.position, made, 1.0, context.chamber.levels())
		else:
			context.chamber.add(result, made[result], context.chamber.levels())
	if heat_per_ml != 0.0:
		context.chamber.add_heat(heat_per_ml * volume)


func describe(_volume: float) -> String:
	var result := into()
	return "became %s" % (result.display_name if result else "nothing")
