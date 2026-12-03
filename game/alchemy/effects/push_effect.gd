class_name PushEffect
extends Effect
## Shoves every creature within reach away from the host, with no damage or
## heat. A creature that drank it pushes others away, not itself.

## Reach, in pixels.
@export var radius: float = 48.0
## Push at the center per mL used, in pixels per second. Halves at the edge.
@export var push_per_ml: float = 20.0


func apply(context: RuleContext, _ingredient: Ingredient, volume: float) -> void:
	for creature: Creature in context.host.get_tree().get_nodes_in_group("creatures"):
		if creature == context.host:
			continue
		var offset := creature.host_position() - context.position
		var distance := offset.length()
		if distance <= radius:
			var away := offset.normalized() if distance > 0.5 else Vector2.DOWN
			creature.push(away * push_per_ml * volume * (1.0 - 0.5 * distance / radius))


func describe(volume: float) -> String:
	return "pushed, %d px/s" % roundi(push_per_ml * volume)
