class_name SimFx
extends Node2D
## Makes the chemistry visible. Every frame it looks at the WorldGrid tiles
## around the camera and draws what the numbers mean: flames and light where
## it's hot, frost where it's freezing, crackling arcs where there's charge.
## Purely visual; it changes nothing in the simulation.

const FIRE_AT := 110.0
const WARM_AT := 55.0
const FROST_AT := -1.0
const SPARK_AT := 6.0
const MAX_LIGHTS := 10

var grid: WorldGrid
var _lights: Array[PointLight2D] = []
var _glow: Node2D
var _frost: Node2D
var _hot: Array = []       # [Vector2 center, temperature]
var _cold: Array = []
var _charged: Array = []   # [Vector2 center, charge]
var _t := 0.0


func _ready() -> void:
	z_index = -4
	_frost = Node2D.new()
	_frost.z_index = -4
	_frost.draw.connect(_draw_frost)
	add_child(_frost)
	_glow = Node2D.new()
	_glow.z_index = 14
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_glow.material = mat
	_glow.draw.connect(_draw_glow)
	add_child(_glow)
	for i in MAX_LIGHTS:
		var l := Fx.make_light(Color(1.0, 0.55, 0.2), 70.0, 0.0, false)
		l.visible = false
		add_child(l)
		_lights.append(l)


func _process(delta: float) -> void:
	if grid == null or grid.rect.size == Vector2i.ZERO:
		return
	_t += delta
	var view := _view_cells()
	_hot.clear()
	_cold.clear()
	_charged.clear()
	var cs := grid.cell_size
	var width := grid.rect.size.x
	for y in range(view.position.y, view.end.y):
		for x in range(view.position.x, view.end.x):
			var cell := Vector2i(x, y)
			var i := grid.index_of(cell)
			if i < 0 or grid.solid[i]:
				continue
			var t := grid.temperature[i]
			var center := (Vector2(cell) + Vector2(0.5, 0.5)) * cs
			if t > WARM_AT:
				_hot.append([center, t])
				if t > FIRE_AT and randf() < delta * clampf((t - FIRE_AT) / 60.0, 0.4, 3.0) * 12.0:
					Fx.burst(&"fire", center + Vector2(randf_range(-5, 5), randf_range(-2, 5)), Color.WHITE, clampf(t / 300.0, 0.6, 1.6))
			elif t < FROST_AT:
				_cold.append([center, t])
				if randf() < delta * 0.8:
					Fx.burst(&"frost", center, Color.WHITE, 0.5)
			var c := grid.charge[i]
			if c > SPARK_AT:
				_charged.append([center, c])
				if randf() < delta * c * 0.15:
					Fx.burst(&"spark", center + Vector2(randf_range(-6, 6), randf_range(-6, 6)), Color.WHITE, 0.5)
	_burning_hosts(delta, view)
	_place_lights()
	_glow.queue_redraw()
	_frost.queue_redraw()


func _view_cells() -> Rect2i:
	var cam := get_viewport().get_camera_2d()
	var vp := get_viewport_rect().size
	var center := cam.get_screen_center_position() if cam else vp / 2.0
	var tl := grid.cell_of(center - vp / 2.0) - Vector2i(2, 2)
	var br := grid.cell_of(center + vp / 2.0) + Vector2i(3, 3)
	var r := Rect2i(tl, br - tl)
	return r.intersection(grid.rect)


## Spills and clouds hotter than FIRE_AT burn visibly over their whole area,
## even where they lie on a tile the grid doesn't track (against a wall).
func _burning_hosts(delta: float, view: Rect2i) -> void:
	var area := Rect2(Vector2(view.position * grid.cell_size), Vector2(view.size * grid.cell_size))
	for host in get_tree().get_nodes_in_group("hosts"):
		if not (host is Spill or host is GasCloud) or host.is_queued_for_deletion():
			continue
		var p: Vector2 = host.global_position
		if not area.has_point(p):
			continue
		var t: float = host.chamber.temperature
		if t > FIRE_AT:
			_hot.append([p, t])
			var r: float = host.radius()
			var count := delta * clampf(r * 1.5, 4.0, 40.0)
			while count > 0.0:
				if randf() < count:
					var off := Vector2.from_angle(randf() * TAU) * sqrt(randf()) * r
					Fx.burst(&"fire", p + Vector2(off.x, off.y * 0.6), Color.WHITE, 1.0)
				count -= 1.0
		elif t < FROST_AT - 4.0 and randf() < delta * 2.0:
			Fx.burst(&"frost", p, Color.WHITE, 0.6)


## Puts the pooled lights on the hottest and most charged tiles in view.
func _place_lights() -> void:
	var sources: Array = []
	for h in _hot:
		if h[1] > FIRE_AT:
			sources.append([h[0], h[1], Color(1.0, 0.5, 0.18)])
	for c in _charged:
		if c[1] > 15.0:
			sources.append([c[0], c[1] * 8.0, Color(0.6, 0.75, 1.0)])
	sources.sort_custom(func(a, b): return a[1] > b[1])
	# Skip sources too close to a brighter one already lit.
	var used: Array[Vector2] = []
	var n := 0
	for s in sources:
		if n >= MAX_LIGHTS:
			break
		var close := false
		for u in used:
			if u.distance_to(s[0]) < 40.0:
				close = true
				break
		if close:
			continue
		used.append(s[0])
		var l := _lights[n]
		l.visible = true
		l.global_position = s[0]
		l.color = s[2]
		var flicker := 0.85 + 0.15 * sin(_t * 17.0 + s[0].x) + 0.1 * sin(_t * 31.0 + s[0].y)
		l.energy = clampf(s[1] / 250.0, 0.4, 1.6) * flicker
		l.texture_scale = clampf(s[1] / 200.0, 0.5, 1.2)
		n += 1
	for i in range(n, MAX_LIGHTS):
		_lights[i].visible = false


func _draw_glow() -> void:
	var cs := float(grid.cell_size)
	var soft := Fx.light_texture()
	for h in _hot:
		var t: float = h[1]
		var k := clampf((t - WARM_AT) / 300.0, 0.0, 1.0)
		var r := cs * (0.9 + 0.6 * k)
		_glow.draw_texture_rect(soft, Rect2(h[0] - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(0.9, 0.32, 0.06, 0.05 + 0.3 * k))
	# Lightning: jagged arcs between neighbouring charged tiles.
	for i in _charged.size():
		var a: Vector2 = _charged[i][0]
		var ca: float = _charged[i][1]
		_glow.draw_texture_rect(soft, Rect2(a - Vector2(cs, cs), Vector2(cs, cs) * 2.0), false, Color(0.4, 0.55, 1.0, clampf(ca / 100.0, 0.05, 0.35)))
		for j in range(i + 1, _charged.size()):
			var b: Vector2 = _charged[j][0]
			if a.distance_squared_to(b) <= cs * cs * 1.1 and randf() < 0.5:
				_arc(a, b, clampf(ca / 60.0, 0.3, 1.0))


func _arc(a: Vector2, b: Vector2, strength: float) -> void:
	var pts := PackedVector2Array([a])
	var steps := 4
	var normal := (b - a).orthogonal().normalized()
	for s in range(1, steps):
		pts.append(a.lerp(b, float(s) / steps) + normal * randf_range(-4, 4))
	pts.append(b)
	_glow.draw_polyline(pts, Color(0.75, 0.85, 1.0, 0.8 * strength), 1.0)


func _draw_frost() -> void:
	var cs := float(grid.cell_size)
	for c in _cold:
		var k := clampf((FROST_AT - c[1]) / 20.0, 0.15, 1.0)
		var p: Vector2 = c[0]
		_frost.draw_rect(Rect2(p - Vector2(cs, cs) * 0.5, Vector2(cs, cs)), Color(0.75, 0.9, 1.0, 0.22 * k))
		# Crystal flecks, fixed per tile.
		var seed := int(p.x * 13.0 + p.y * 7.0)
		for n in 5:
			var off := Vector2(((seed * (n + 3)) % 13) - 6.0, ((seed * (n + 7)) % 11) - 5.0)
			_frost.draw_rect(Rect2(p + off, Vector2(1, 1)), Color(0.9, 0.97, 1.0, 0.7 * k))
