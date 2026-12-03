class_name BlobShadow
extends Node2D
## A soft oval shadow under a character, so they sit on the ground.

var radius := 7.0


func _ready() -> void:
	z_index = -1
	show_behind_parent = true


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, radius, Color(0, 0, 0, 0.32))
	draw_circle(Vector2.ZERO, radius * 0.65, Color(0, 0, 0, 0.2))
	draw_set_transform(Vector2.ZERO)
