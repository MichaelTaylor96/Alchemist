class_name Explosion
extends Node2D
## The flash, fireball and shockwave of an explosion. Only a visual: the
## blast's effects are applied by Reactions.explode().

const DURATION := 0.45

var radius := 16.0
var _age := 0.0


func _ready() -> void:
	z_index = 4
	var size := clampf(radius / 20.0, 0.5, 3.0)
	Fx.burst(&"explosion", global_position, Color.WHITE, size)
	Fx.light_flash(global_position, Color(1.0, 0.65, 0.3), radius * 4.0 + 40.0, 2.5, 0.6)
	Fx.shake(clampf(radius / 40.0, 0.25, 0.9))
	Fx.flash(Color(1.0, 0.85, 0.6), clampf(radius / 120.0, 0.08, 0.3))
	if radius > 30.0:
		Fx.hitstop(0.06)
	Sfx.play(&"explosion", global_position, clampf(radius / 10.0 - 6.0, -6.0, 4.0))
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = mat


func _process(delta: float) -> void:
	_age += delta
	if _age >= DURATION:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var t := _age / DURATION
	# A white-hot core that fades fast, and a ring that rushes out.
	draw_circle(Vector2.ZERO, radius * (0.35 + 0.4 * t), Color(1.0, 0.9, 0.6, 0.9 * (1.0 - t) * (1.0 - t)))
	draw_circle(Vector2.ZERO, radius * (0.2 + 0.2 * t), Color(1.0, 1.0, 0.9, maxf(0.0, 1.0 - t * 3.0)))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.6))
	draw_arc(Vector2.ZERO, radius * (0.4 + 0.8 * t), 0.0, TAU, 40, Color(1.0, 0.6, 0.25, 1.0 - t), 3.0 * (1.0 - t) + 1.0)
	draw_set_transform(Vector2.ZERO)
