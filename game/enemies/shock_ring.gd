class_name ShockRing
extends Node2D
## The expanding ring of dust from the Rootwarden's slam.

var radius := 40.0
var _t := 0.0


func _ready() -> void:
	z_index = -1


func _process(delta: float) -> void:
	_t += delta * 2.5
	if _t >= 1.0:
		queue_free()
	queue_redraw()


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.6))
	draw_arc(Vector2.ZERO, radius * _t, 0, TAU, 40, Color(0.85, 0.75, 0.6, 1.0 - _t), 3.0 * (1.0 - _t) + 1.0)
	draw_set_transform(Vector2.ZERO)
