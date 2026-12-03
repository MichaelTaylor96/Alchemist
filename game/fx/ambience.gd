class_name Ambience
extends Node2D
## Atmosphere around the camera: drifting fireflies near glowing mushrooms,
## dust motes, falling leaves and a slow layer of mist over everything.

var level: Node2D
var _fireflies: Array = []   # [pos, vel, phase, color]
var _leaves: Array = []      # [pos, vel, spin, color]
var _mist: ColorRect
var _t := 0.0


func _ready() -> void:
	z_index = 18
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = mat
	_mist = ColorRect.new()
	_mist.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mist.z_index = 17
	_mist.z_as_relative = false
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://game/fx/mist.gdshader")
	_mist.material = sm
	add_child(_mist)
	var leaves := Node2D.new()
	leaves.z_index = 1
	leaves.name = "Leaves"
	leaves.draw.connect(_draw_leaves.bind(leaves))
	add_child(leaves)


func _process(delta: float) -> void:
	_t += delta
	var cam := get_viewport().get_camera_2d()
	if cam == null:
		return
	var center := cam.get_screen_center_position()
	var vp := get_viewport_rect().size
	_mist.position = center - vp * 0.5 - Vector2(16, 16)
	_mist.size = vp + Vector2(32, 32)
	# Fireflies gather around glowing things near the camera.
	if _fireflies.size() < 40:
		for spot in get_tree().get_nodes_in_group("glow_spots"):
			if spot.global_position.distance_to(center) < vp.x * 0.7 and randf() < delta * 0.6:
				var color: Color = spot.get_meta("firefly_color", Color(0.8, 1.0, 0.5))
				_fireflies.append([spot.global_position + Vector2(randf_range(-20, 20), randf_range(-24, 0)), Vector2.ZERO, randf() * TAU, color, randf_range(5.0, 9.0)])
	for f in _fireflies:
		f[1] += Vector2(randf_range(-1, 1), randf_range(-1, 1)) * 30.0 * delta
		f[1] = f[1].limit_length(10.0)
		f[0] += f[1] * delta
		f[4] -= delta
	_fireflies = _fireflies.filter(func(f): return f[4] > 0.0)
	# Leaves drift down across the view now and then.
	if _leaves.size() < 14 and randf() < delta * 1.2:
		var colors := [Color(0.55, 0.35, 0.15), Color(0.35, 0.45, 0.18), Color(0.65, 0.45, 0.2)]
		_leaves.append([center + Vector2(randf_range(-vp.x * 0.6, vp.x * 0.5), -vp.y * 0.6), Vector2(randf_range(4, 14), randf_range(10, 18)), randf() * TAU, colors[randi() % 3], 0.0])
	for l in _leaves:
		l[2] += delta * 3.0
		l[0] += (l[1] + Vector2(sin(l[2]) * 12.0, 0)) * delta
		l[4] += delta
	_leaves = _leaves.filter(func(l): return l[4] < 12.0)
	_fade_trees(center, vp)
	queue_redraw()
	get_node("Leaves").queue_redraw()


## Trees between the camera and the player turn see-through.
func _fade_trees(center: Vector2, vp: Vector2) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return
	var p := player.global_position
	for tree: Node2D in get_tree().get_nodes_in_group("trees"):
		var t := tree.global_position
		if absf(t.x - center.x) > vp.x * 0.6 or absf(t.y - center.y) > vp.y * 0.7:
			continue
		var hiding := absf(p.x - t.x) < 26.0 and p.y < t.y - 2.0 and p.y > t.y - 64.0
		tree.modulate.a = move_toward(tree.modulate.a, 0.45 if hiding else 1.0, 0.08)


func _draw() -> void:
	for f in _fireflies:
		var pulse := 0.5 + 0.5 * sin(_t * 3.0 + f[2])
		var fade := clampf(f[4], 0.0, 1.0) * clampf(9.0 - f[4], 0.0, 1.0)
		var c: Color = f[3]
		draw_circle(f[0], 2.5, Color(c, 0.12 * pulse * fade))
		draw_rect(Rect2(f[0].round(), Vector2.ONE), Color(c.lightened(0.5), 0.9 * pulse * fade))


func _draw_leaves(node: Node2D) -> void:
	for l in _leaves:
		var dir := Vector2.from_angle(l[2]) * 1.5
		node.draw_line(l[0] - dir, l[0] + dir, l[3], 1.0)
