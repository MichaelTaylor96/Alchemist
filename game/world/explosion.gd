class_name Explosion
extends Node2D
## The flash and ring of an explosion. Only a visual: the blast's effects are
## applied by Reactions.explode().

const DURATION := 0.4

var radius := 16.0
var _age := 0.0


func _ready() -> void:
	z_index = 4


func _process(delta: float) -> void:
	_age += delta
	if _age >= DURATION:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var t := _age / DURATION
	# A bright core that fades fast, and a ring that grows out to the radius.
	draw_circle(Vector2.ZERO, radius * (0.3 + 0.5 * t), Color(1.0, 0.85, 0.4, 0.8 * (1.0 - t) * (1.0 - t)))
	draw_arc(Vector2.ZERO, radius * (0.5 + 0.5 * t), 0.0, TAU, 32, Color(1.0, 0.5, 0.15, 1.0 - t), 2.0)
