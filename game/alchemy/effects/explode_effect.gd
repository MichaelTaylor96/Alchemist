class_name ExplodeEffect
extends Effect
## A blast centered on the host. It heats the ground it covers and aggravates
## every spill and cloud it reaches, and shatters flasks in the air. If it
## goes off inside a carried flask, the flask breaks. The radius grows with
## the square root of the volume, so doubling the dose doesn't double the size.

## Blast radius for 1 mL, in pixels.
@export var radius_per_root_ml: float = 6.0
## Heat spread over the blast area, per mL used.
@export var heat_per_ml: float = 200.0


func radius(volume: float) -> float:
	return radius_per_root_ml * sqrt(volume)


func apply(context: RuleContext, _ingredient: Ingredient, volume: float) -> void:
	context.reactions.explode(context.position, radius(volume), heat_per_ml * volume, context.host, context.chamber)


func describe(volume: float) -> String:
	return "exploded, radius %d px" % roundi(radius(volume))
