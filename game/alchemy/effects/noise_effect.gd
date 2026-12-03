class_name NoiseEffect
extends Effect
## Makes a sound. Every creature within earshot hears it, which for now wakes
## sleepers. Louder with more mL used.

## How far the sound carries for 1 mL, in pixels. Grows with the square root
## of the volume, like an explosion.
@export var radius_per_root_ml: float = 30.0


func radius(volume: float) -> float:
	return radius_per_root_ml * sqrt(volume)


func apply(context: RuleContext, _ingredient: Ingredient, volume: float) -> void:
	var reach := radius(volume)
	for creature: Creature in context.host.get_tree().get_nodes_in_group("creatures"):
		if creature.host_position().distance_to(context.position) <= reach:
			creature.hear(context.position, volume)


func describe(volume: float) -> String:
	return "a noise heard %d px away" % roundi(radius(volume))
