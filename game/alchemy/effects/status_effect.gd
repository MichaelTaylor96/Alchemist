class_name StatusEffect
extends Effect
## Gives a status to the creature the ingredient is in, for a number of
## seconds per mL used. More doses add more time. Does nothing in a spill,
## cloud or flask.

@export var status: Status.Kind = Status.Kind.ASLEEP
@export var seconds_per_ml: float = 0.2


func apply(context: RuleContext, _ingredient: Ingredient, volume: float) -> void:
	if context.host is Creature:
		context.host.extend_status(status, seconds_per_ml * volume)


func describe(volume: float) -> String:
	return "%s for %.1f s" % [Status.name_of(status), seconds_per_ml * volume]
