class_name Spill
extends Node2D
## Ingredients lying on the ground in one spot: a puddle for liquids, a dusty
## pile of grains for powders, or both together. Gases don't settle; they
## become a GasCloud instead. It's a host: it trades heat with the ground.

## What's in the spill. Its capacity is unlimited.
var chamber := Chamber.new()
## How widely it's spread. A splash from a thrown vessel spreads more than a
## careful pour of the same volume.
var spread := 1.0
## Keeps each powder grain in the same place every time the spill is redrawn.
var _grain_seed := randi()


func _init() -> void:
	add_to_group("hosts")
	chamber.capacity = INF
	chamber.changed.connect(_on_changed)


func _on_changed() -> void:
	# Reactions can use a spill up completely.
	if chamber.is_empty():
		queue_free()
	queue_redraw()


## Roughly how far the spill reaches from its center, in pixels.
func radius() -> float:
	return sqrt(chamber.total()) * 1.3 * spread


func _draw() -> void:
	var liquid_volume := 0.0
	var liquid_color := Color(0, 0, 0, 0)
	for ingredient in chamber.contents:
		if ingredient.form == Ingredient.Form.LIQUID:
			liquid_volume += chamber.contents[ingredient]
			liquid_color += ingredient.color * chamber.contents[ingredient]
	# Puddle: a flattened circle, so it looks like it lies on the ground.
	if liquid_volume > 0.0:
		var r := sqrt(liquid_volume) * 1.3 * spread
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.6))
		draw_circle(Vector2.ZERO, r, Color(liquid_color / liquid_volume, 0.85))
		draw_circle(Vector2(-r * 0.3, -r * 0.3), r * 0.25, Color(1, 1, 1, 0.15))
		draw_set_transform(Vector2.ZERO)
	# Powder: single-pixel grains scattered over the same area.
	var rng := RandomNumberGenerator.new()
	rng.seed = _grain_seed
	var r := radius()
	for ingredient in chamber.contents:
		if ingredient.form != Ingredient.Form.POWDER:
			continue
		var grains := mini(int(chamber.contents[ingredient] * 0.8), 300)
		for i in grains:
			var p := Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * r
			draw_rect(Rect2(Vector2(p.x, p.y * 0.6), Vector2.ONE), ingredient.color)


# --- Host -------------------------------------------------------------------
# A host is anything in the "hosts" group. Reactions trades heat between each
# host's chambers and the world grid cell it's standing in.

## How quickly it takes on its cell's temperature: the share of the way it
## moves toward an even temperature each tick, from 0 to 1.
var heat_coupling := 0.5


func host_chambers() -> Array[Chamber]:
	return [chamber]


func host_position() -> Vector2:
	return global_position
