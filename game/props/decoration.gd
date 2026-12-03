class_name Decoration
extends StaticBody2D
## Scenery: rocks, pillars, graves, trees and glowing mushrooms. Solid ones
## get a small collision box at their base. Built in code by Level.

const ART := "res://assets/art/props/"


static func create(art: String, solid: bool) -> Decoration:
	var d := Decoration.new()
	var s := Sprite2D.new()
	s.texture = load(ART + art + ".png")
	s.offset = Vector2(0, -s.texture.get_height() / 2.0 + 2)
	d.add_child(s)
	if solid:
		var w := minf(s.texture.get_width() - 4, 14)
		_box(d, Vector2(w, 6))
	else:
		d.collision_layer = 0
	return d


static func create_tree(variant: int, sway: Shader, solid := true) -> Decoration:
	var d := Decoration.new()
	d.add_to_group("trees")
	var s := Sprite2D.new()
	s.texture = load(ART + "tree_%d.png" % variant)
	s.offset = Vector2(0, -s.texture.get_height() / 2.0 + 3)
	var mat := ShaderMaterial.new()
	mat.shader = sway
	mat.set_shader_parameter("amount", 1.4)
	s.material = mat
	d.add_child(s)
	# Only the trunk blocks; the canopy overlaps the walls behind. Trees at
	# the forest's edge stand on solid tiles already, so they need no box.
	if solid:
		_box(d, Vector2(8, 5))
	else:
		d.collision_layer = 0
	return d


static func create_mushrooms(glow: bool) -> Decoration:
	var d := create("mushrooms_glow" if glow else "mushrooms_arcane", false)
	var color := Color(0.3, 0.95, 0.85) if glow else Color(0.75, 0.45, 1.0)
	var light := Fx.make_light(color, 40.0, 0.9)
	light.position = Vector2(0, -6)
	d.add_child(light)
	var mat := CanvasItemMaterial.new()
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	d.get_child(0).material = mat
	d.set_meta("firefly_color", color)
	d.add_to_group("glow_spots")
	# A slow, uneven pulse.
	var tw := d.create_tween().set_loops()
	var e := randf_range(0.6, 0.9)
	tw.tween_property(light, "energy", e * 1.3, randf_range(1.2, 2.0)).set_trans(Tween.TRANS_SINE)
	tw.tween_property(light, "energy", e, randf_range(1.2, 2.0)).set_trans(Tween.TRANS_SINE)
	return d


static func _box(body: StaticBody2D, size: Vector2) -> void:
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = size
	shape.shape = rect
	shape.position = Vector2(0, -size.y / 2.0 + 1)
	body.add_child(shape)
