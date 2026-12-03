class_name GasCloud
extends Node2D
## Gas released into the world. It drifts slowly, spreads out and fades away.

## How long a cloud lasts after gas was last added to it, in seconds.
const LIFETIME := 12.0

var chamber := Chamber.new()
var age := 0.0
var _drift := Vector2.from_angle(randf() * TAU) * 4.0


func _init() -> void:
	add_to_group("hosts")
	chamber.capacity = INF
	# Topping a cloud up keeps it around longer.
	chamber.changed.connect(_on_changed)
	z_index = 3  # Above the player and walls.


func _on_changed() -> void:
	age = 0.0
	# Reactions can use a cloud up completely, such as by igniting it.
	if chamber.is_empty():
		queue_free()


func radius() -> float:
	return sqrt(chamber.total()) * 1.6 * (1.0 + age * 0.08)


func _process(delta: float) -> void:
	age += delta
	position += _drift * delta
	if age >= LIFETIME:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var r := radius()
	var color := Color(chamber.mixed_color(), 0.4 * (1.0 - age / LIFETIME))
	# A few overlapping, slowly shifting circles make it look puffy.
	for i in 5:
		var offset := Vector2.from_angle(i * TAU / 5.0 + age * 0.4) * r * 0.4
		draw_circle(offset, r * 0.6, color)


# --- Host -------------------------------------------------------------------
# A host is anything in the "hosts" group. Reactions trades heat between each
# host's chambers and the world grid cell it's standing in.

## How quickly it takes on its cell's temperature: the share of the way it
## moves toward an even temperature each tick, from 0 to 1.
var heat_coupling := 0.2  # Gas trades heat with the ground less than a puddle does.


func host_chambers() -> Array[Chamber]:
	return [chamber]


func host_position() -> Vector2:
	return global_position
