class_name Grate
extends StaticBody2D
## Rusted iron bars filling one tile. Solid to walk into and to throw
## through, but heat and puddles pass underneath.


func _ready() -> void:
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(16, 6)
	shape.shape = rect
	shape.position = Vector2(0, -3)
	add_child(shape)


func _draw() -> void:
	var dark := Color(0.12, 0.1, 0.12)
	var iron := Color(0.36, 0.32, 0.34)
	var rust := Color(0.45, 0.25, 0.16)
	draw_rect(Rect2(-8, -22, 16, 2), dark)
	draw_rect(Rect2(-8, -21, 16, 1), iron)
	for x in [-6, -2, 2, 6]:
		draw_rect(Rect2(x - 1, -22, 3, 22), dark)
		draw_rect(Rect2(x, -21, 1, 21), iron)
		draw_rect(Rect2(x, -10 + (x % 3), 1, 3), rust)
	draw_rect(Rect2(-8, -1, 16, 1), dark)
