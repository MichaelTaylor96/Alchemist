class_name HeatEffect
extends Effect
## Gives off heat, or soaks it up if the amount is negative. The heat goes
## into the rest of the host's contents, or into the ground if nothing is left.
## In a creature it goes straight into the body.

## Heat per mL used. See Heat for what the units mean.
@export var heat_per_ml: float = 40.0


func apply(context: RuleContext, _ingredient: Ingredient, volume: float) -> void:
	var heat := heat_per_ml * volume
	if context.host is Creature:
		context.host.add_body_heat(heat)
	elif context.chamber.is_empty():
		context.grid.add_heat(context.position, heat)
	else:
		context.chamber.add_heat(heat)


func describe(volume: float) -> String:
	return "%+d heat" % roundi(heat_per_ml * volume)
