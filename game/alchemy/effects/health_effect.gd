class_name HealthEffect
extends Effect
## Heals the creature the ingredient is in, or hurts it if the amount is
## negative. Does nothing in a spill, cloud or flask.

## Health per mL used. Negative hurts.
@export var health_per_ml: float = 1.0


func apply(context: RuleContext, _ingredient: Ingredient, volume: float) -> void:
	if context.host is Creature:
		var amount := health_per_ml * volume
		if amount >= 0.0:
			context.host.heal(amount)
		else:
			context.host.hurt(-amount)


func describe(volume: float) -> String:
	return "%+.1f health" % (health_per_ml * volume)
