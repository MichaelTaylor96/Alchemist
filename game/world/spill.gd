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
## Keeps each powder grain and puddle lobe in the same place every redraw.
var _grain_seed := randi()
var _t := randf() * 10.0
var _lobes: Array = []


func _init() -> void:
	add_to_group("hosts")
	chamber.capacity = INF
	chamber.changed.connect(_on_changed)
	var rng := RandomNumberGenerator.new()
	rng.seed = _grain_seed
	# A puddle is a few overlapping blobs, so it has an uneven edge.
	for i in 6:
		_lobes.append([Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.2, 0.55), rng.randf_range(0.45, 0.7)])


func _on_changed() -> void:
	# Reactions can use a spill up completely.
	if chamber.is_empty():
		queue_free()
	queue_redraw()


## Roughly how far the spill reaches from its center, in pixels.
func radius() -> float:
	return sqrt(chamber.total()) * 1.3 * spread


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var liquid_volume := 0.0
	var liquid_color := Color(0, 0, 0, 0)
	for ingredient in chamber.contents:
		if ingredient.form == Ingredient.Form.LIQUID:
			liquid_volume += chamber.contents[ingredient]
			liquid_color += ingredient.color * chamber.contents[ingredient]
	var temp := chamber.temperature
	# Puddle: flattened blobs, so it looks like it lies on the ground.
	if liquid_volume > 0.0:
		var c := liquid_color / liquid_volume
		var r := sqrt(liquid_volume) * 1.3 * spread
		if temp < 0.0:
			c = c.lerp(Color(0.85, 0.95, 1.0), clampf(-temp / 20.0, 0.0, 0.6))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.6))
		# dark wet rim, then the body, then a lighter core
		for lobe in _lobes:
			draw_circle(lobe[0] * r, r * lobe[1] + 1.5, Color(c.darkened(0.6), 0.55))
		draw_circle(Vector2.ZERO, r * 0.75 + 1.5, Color(c.darkened(0.6), 0.55))
		for lobe in _lobes:
			draw_circle(lobe[0] * r, r * lobe[1], Color(c.darkened(0.2), 0.9))
		draw_circle(Vector2.ZERO, r * 0.75, Color(c.darkened(0.2), 0.9))
		draw_circle(Vector2(r * 0.05, r * 0.08), r * 0.5, Color(c, 0.9))
		# glints that slide slowly across the surface
		var g := Vector2(sin(_t * 0.7) * 0.15 - 0.3, -0.35) * r
		draw_circle(g, maxf(r * 0.12, 1.0), Color(1, 1, 1, 0.28))
		draw_circle(g + Vector2(r * 0.18, r * 0.05), maxf(r * 0.05, 0.6), Color(1, 1, 1, 0.22))
		# ripples on hot puddles
		if temp > 60.0:
			var rr := fmod(_t * 8.0, r * 0.7)
			draw_arc(Vector2(r * 0.1, 0), rr, 0, TAU, 20, Color(1, 0.9, 0.7, 0.3 * (1.0 - rr / (r * 0.7))), 1.0)
		draw_set_transform(Vector2.ZERO)
	# Powder: single-pixel grains scattered over the same area.
	var rng := RandomNumberGenerator.new()
	rng.seed = _grain_seed
	var rad := radius()
	for ingredient in chamber.contents:
		if ingredient.form != Ingredient.Form.POWDER:
			continue
		var grains := mini(int(chamber.contents[ingredient] * 0.8), 300)
		var dark := ingredient.color.darkened(0.45)
		for i in grains:
			var p := Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * rad
			var q := Vector2(p.x, p.y * 0.6).round()
			draw_rect(Rect2(q + Vector2(0, 1), Vector2.ONE), dark)
			draw_rect(Rect2(q, Vector2.ONE), ingredient.color)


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
