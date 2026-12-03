class_name FloatingText
extends Node2D
## Damage numbers and other short words that pop up, drift and fade.

const FONT := preload("res://assets/fonts/Silkscreen-Regular.ttf")

var _text := ""
var _color := Color.WHITE
var _age := 0.0
var _vel := Vector2.ZERO
var _size := 8


func setup(text: String, color: Color, big: bool) -> void:
	_text = text
	_color = color
	_size = 16 if big else 8
	_vel = Vector2(randf_range(-15, 15), -55)
	z_index = 30


func _process(delta: float) -> void:
	_age += delta
	_vel.y += 110 * delta
	position += _vel * delta
	if _age > 0.9:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var a := clampf(1.6 - _age * 1.8, 0.0, 1.0)
	var pop := 1.0 + maxf(0.0, 0.25 - _age) * 2.0
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * pop)
	var w := FONT.get_string_size(_text, HORIZONTAL_ALIGNMENT_LEFT, -1, _size).x
	draw_string_outline(FONT, Vector2(-w / 2, 0), _text, HORIZONTAL_ALIGNMENT_LEFT, -1, _size, 3, Color(0.05, 0.02, 0.05, a))
	draw_string(FONT, Vector2(-w / 2, 0), _text, HORIZONTAL_ALIGNMENT_LEFT, -1, _size, Color(_color, a))
