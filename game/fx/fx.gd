extends Node
## Game feel in one place: particles, screen shake, hit-stop, flashes, and
## the full-screen finishing shader. An autoload, so anything can call
## Fx.burst(&"glass", position) or Fx.shake(0.4).

const POST_SHADER := preload("res://game/fx/post_process.gdshader")
## At most this many lights cast shadows at once: the ones nearest the
## camera. Every shadow-casting light redraws the level's occluders each
## frame, so a burning bramble wall could otherwise add a dozen of them.
const MAX_SHADOW_LIGHTS := 4

## Camera shake amount, 0 to 1. Decays on its own; CameraRig reads it.
var trauma := 0.0
## 0 to 1, drives the red edge pulse. The HUD sets it from the player's health.
var danger := 0.0

var _post: ShaderMaterial
var _post_layer: CanvasLayer
var _flash := Color(1, 1, 1, 0)
var _chroma := 0.0
var _hitstop_left := 0.0
var _light_tex: Texture2D
var _world_add: FxParticles
var _world_mix: FxParticles
var _rng := RandomNumberGenerator.new()
var _shadow_wait := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_post_layer = CanvasLayer.new()
	_post_layer.layer = 100
	add_child(_post_layer)
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_post = ShaderMaterial.new()
	_post.shader = POST_SHADER
	rect.material = _post
	_post_layer.add_child(rect)
	add_child(preload("res://game/debug/perf_overlay.gd").new())


## Turns the finishing pass on or off (the sandbox and tests may not want it).
func set_post_enabled(on: bool) -> void:
	_post_layer.visible = on


func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.001)
	trauma = maxf(trauma - real * 1.4, 0.0)
	_flash.a = maxf(_flash.a - real * 3.0, 0.0)
	_chroma = maxf(_chroma - real * 2.5, 0.0)
	_post.set_shader_parameter("flash_color", _flash)
	_post.set_shader_parameter("chroma", _chroma)
	_post.set_shader_parameter("danger", danger)
	if _hitstop_left > 0.0:
		_hitstop_left -= real
		if _hitstop_left <= 0.0:
			Engine.time_scale = 1.0
	_shadow_wait -= real
	if _shadow_wait <= 0.0:
		_shadow_wait = 0.2
		_budget_shadows()


## Gives shadows to the few shadow-casting lights nearest the camera and
## turns them off on the rest.
func _budget_shadows() -> void:
	var cam := get_viewport().get_camera_2d()
	if cam == null:
		return
	var center := cam.get_screen_center_position()
	var lights: Array[Node] = get_tree().get_nodes_in_group("shadow_lights")
	var ranked: Array = []
	for light: PointLight2D in lights:
		if light.is_visible_in_tree() and light.enabled and light.energy > 0.05:
			ranked.append([light.global_position.distance_squared_to(center), light])
		else:
			light.shadow_enabled = false
	ranked.sort_custom(func(a, b): return a[0] < b[0])
	for i in ranked.size():
		ranked[i][1].shadow_enabled = i < MAX_SHADOW_LIGHTS


# ------------------------------------------------------------- screen

func shake(amount: float) -> void:
	trauma = clampf(trauma + amount, 0.0, 1.0)


func flash(color: Color, strength := 0.5) -> void:
	_flash = Color(color, maxf(_flash.a, strength))


func chroma(amount: float) -> void:
	_chroma = maxf(_chroma, amount)


## Freezes the game for a moment so a big hit lands.
func hitstop(seconds: float, scale := 0.05) -> void:
	_hitstop_left = maxf(_hitstop_left, seconds)
	Engine.time_scale = scale


# ------------------------------------------------------------- lights

## A soft round texture for PointLight2Ds.
func light_texture() -> Texture2D:
	if _light_tex == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.35, Color(1, 1, 1, 0.55))
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 256
		t.height = 256
		_light_tex = t
	return _light_tex


## Makes a PointLight2D with sensible defaults. `radius` is in pixels.
func make_light(color: Color, radius: float, energy := 1.0, shadows := false) -> PointLight2D:
	var light := PointLight2D.new()
	light.texture = light_texture()
	light.color = color
	light.energy = energy
	light.texture_scale = radius / 128.0
	# Height matters for normal-mapped tiles: a light at height 0 shines
	# along the floor and lights nothing.
	light.height = radius * 0.35
	light.shadow_enabled = shadows
	if shadows:
		light.add_to_group("shadow_lights")
		light.shadow_filter = Light2D.SHADOW_FILTER_PCF5
		light.shadow_filter_smooth = 1.5
		light.shadow_color = Color(0, 0, 0, 0.85)
	return light


## A light that blooms and fades, for explosions and impacts.
func light_flash(at: Vector2, color: Color, radius: float, energy := 2.0, duration := 0.35) -> void:
	var host := _host()
	if host == null:
		return
	var light := make_light(color, radius, energy)
	light.global_position = at
	host.add_child(light)
	var tw := light.create_tween()
	tw.tween_property(light, "energy", 0.0, duration).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(light.queue_free)


# ------------------------------------------------------------- particles

func _host() -> Node:
	var scene := get_tree().current_scene
	return scene


func _layers() -> bool:
	var host := _host()
	if host == null:
		return false
	if not is_instance_valid(_world_add) or _world_add.get_parent() != host:
		_world_mix = FxParticles.new()
		_world_mix.z_index = 15
		_world_mix.name = "FxMix"
		host.add_child(_world_mix)
		_world_add = FxParticles.new()
		_world_add.z_index = 16
		_world_add.name = "FxAdd"
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		_world_add.material = mat
		host.add_child(_world_add)
	return true


func _r(a: float, b: float) -> float:
	return _rng.randf_range(a, b)


func _dir(spread := TAU, base := 0.0) -> Vector2:
	return Vector2.from_angle(base + _r(-spread / 2.0, spread / 2.0))


## Spawns one of the named effects at a point. `color` tints effects that
## take one (splashes, magic). `dir` aims directional effects.
func burst(kind: StringName, at: Vector2, color := Color.WHITE, amount := 1.0, dir := Vector2.ZERO) -> void:
	if not _layers():
		return
	var A := _world_add
	var M := _world_mix
	var base_ang := dir.angle() if dir != Vector2.ZERO else 0.0
	match kind:
		&"fire":  # a single lick of flame, called often by burning things
			for i in int(2 * amount):
				A.spawn(at + Vector2(_r(-4, 4), _r(-2, 2)), Vector2(_r(-6, 6), _r(-30, -14)), _r(0.35, 0.7),
						_r(2.5, 4.0), 0.5, Color(1.0, 0.75, 0.3, 0.9), Color(0.8, 0.15, 0.02, 0.0), -20, 1.0)
			if _rng.randf() < 0.25 * amount:
				A.spawn(at + Vector2(_r(-4, 4), -2), Vector2(_r(-12, 12), _r(-50, -25)), _r(0.6, 1.2),
						1.0, 0.6, Color(1.0, 0.85, 0.4), Color(1.0, 0.3, 0.05, 0.0), -10, 0.5)
			if _rng.randf() < 0.2 * amount:
				M.spawn(at + Vector2(_r(-3, 3), -6), Vector2(_r(-4, 4), _r(-16, -8)), _r(1.0, 1.8),
						2.0, 6.0, Color(0.12, 0.1, 0.1, 0.35), Color(0.1, 0.1, 0.12, 0.0), -4, 0.4, FxParticles.Shape.CIRCLE)
		&"frost":
			for i in int(2 * amount):
				A.spawn(at + Vector2(_r(-6, 6), _r(-4, 4)), Vector2(_r(-3, 3), _r(-6, 2)), _r(0.6, 1.2),
						1.0, 0.0, Color(0.7, 0.9, 1.0, 0.8), Color(0.4, 0.6, 1.0, 0.0), 0, 0.5)
		&"spark":
			for i in int(3 * amount):
				var d := _dir()
				A.spawn(at, d * _r(30, 90), _r(0.1, 0.3), 1.0, 0.5, Color(1.0, 1.0, 0.7), Color(0.5, 0.6, 1.0, 0.0), 0, 4.0, FxParticles.Shape.STREAK)
		&"explosion":
			var r := 10.0 * amount
			for i in int(26 * amount):
				var d := _dir()
				A.spawn(at, d * _r(20, 110) * sqrt(amount), _r(0.3, 0.7), _r(3, 7) * sqrt(amount), 0.5,
						Color(1.0, 0.9, 0.55), Color(0.9, 0.2, 0.03, 0.0), -30, 3.0, FxParticles.Shape.CIRCLE)
			for i in int(14 * amount):
				var d := _dir()
				A.spawn(at, d * _r(80, 220), _r(0.2, 0.6), 1.2, 0.5, Color(1.0, 0.95, 0.7), Color(1.0, 0.4, 0.1, 0.0), 120, 1.5, FxParticles.Shape.STREAK)
			for i in int(16 * amount):
				var d := _dir()
				M.spawn(at + d * _r(0, r), d * _r(10, 40) + Vector2(0, -12), _r(0.9, 1.8), _r(4, 7) * sqrt(amount), _r(9, 14) * sqrt(amount),
						Color(0.16, 0.13, 0.12, 0.6), Color(0.1, 0.1, 0.12, 0.0), -8, 1.6, FxParticles.Shape.CIRCLE)
		&"glass":
			for i in 14:
				var d := _dir()
				A.spawn(at, d * _r(30, 100) + Vector2(0, -30), _r(0.3, 0.6), 1.0, 1.0, Color(0.85, 0.95, 1.0, 0.9), Color(0.6, 0.8, 1.0, 0.0), 260, 1.0)
		&"splash":
			for i in int(16 * amount):
				var d := _dir()
				M.spawn(at + Vector2(0, -2), Vector2(d.x * _r(20, 70), d.y * _r(10, 35) - _r(20, 60)), _r(0.3, 0.6),
						_r(1.0, 2.0), 0.8, Color(color, 0.95), Color(color.darkened(0.3), 0.0), 220, 0.8)
		&"pour":
			M.spawn(at + Vector2(_r(-2, 2), 0), Vector2(_r(-25, 25), _r(-40, -15)), _r(0.2, 0.4),
					1.2, 0.6, Color(color, 0.9), Color(color, 0.0), 260, 0.5)
		&"dust":
			for i in int(3 * amount):
				M.spawn(at + Vector2(_r(-3, 3), 0), Vector2(_r(-12, 12) - dir.x * 10, _r(-8, -2)), _r(0.3, 0.6),
						_r(1.0, 2.0), _r(3, 4), Color(0.55, 0.5, 0.42, 0.35), Color(0.5, 0.45, 0.4, 0.0), 0, 3.0, FxParticles.Shape.CIRCLE)
		&"harvest":
			for i in 14:
				var d := _dir()
				A.spawn(at, d * _r(15, 45) + Vector2(0, -20), _r(0.5, 1.0), 1.5, 0.0, Color(color, 1.0), Color(color, 0.0), -20, 2.0)
			for i in 6:
				A.spawn(at + Vector2(_r(-6, 6), _r(-4, 4)), Vector2(0, _r(-30, -15)), _r(0.6, 1.1), 1.0, 0.0, Color(1, 1, 0.9), Color(color, 0.0), 0, 1.0)
		&"heal":
			for i in int(6 * amount):
				A.spawn(at + Vector2(_r(-7, 7), _r(-14, 0)), Vector2(_r(-4, 4), _r(-24, -12)), _r(0.5, 0.9), 1.5, 0.0, Color(0.6, 1.0, 0.6), Color(0.2, 0.9, 0.5, 0.0), 0, 0.5)
		&"hit":
			for i in int(8 * amount):
				var d := _dir(1.6, base_ang)
				M.spawn(at, d * _r(30, 90), _r(0.2, 0.45), _r(1.0, 2.0), 0.5, color, Color(color, 0.0), 160, 2.0)
			for i in 4:
				A.spawn(at, _dir(1.2, base_ang) * _r(60, 120), _r(0.08, 0.16), 1.0, 0.5, Color(1, 1, 0.9), Color(1, 0.8, 0.5, 0.0), 0, 5.0, FxParticles.Shape.STREAK)
		&"magic":
			for i in int(10 * amount):
				var d := _dir()
				A.spawn(at + d * _r(0, 6), d * _r(8, 30), _r(0.5, 1.1), _r(1.0, 2.0), 0.0, Color(color, 1.0), Color(color.lightened(0.4), 0.0), -10, 1.5)
		&"steam":
			for i in int(2 * amount):
				M.spawn(at + Vector2(_r(-4, 4), _r(-2, 2)), Vector2(_r(-5, 5), _r(-20, -10)), _r(0.8, 1.5), 2.0, 6.0,
						Color(0.85, 0.9, 0.95, 0.25), Color(0.9, 0.9, 1.0, 0.0), -5, 0.5, FxParticles.Shape.CIRCLE)
		&"death":
			for i in 30:
				var d := _dir()
				A.spawn(at + Vector2(0, -8), d * _r(10, 60), _r(0.6, 1.4), _r(1.5, 3.0), 0.0, Color(color, 1.0), Color(color.darkened(0.5), 0.0), -15, 1.5)
			for i in 12:
				var d := _dir()
				M.spawn(at + Vector2(0, -6) + d * 4, d * _r(5, 25), _r(1.0, 2.0), 3.0, 9.0, Color(0.1, 0.08, 0.1, 0.5), Color(0.1, 0.1, 0.1, 0.0), -6, 1.0, FxParticles.Shape.CIRCLE)
		&"fireflies":
			A.spawn(at, _dir() * _r(2, 6), _r(3.0, 6.0), 1.0, 1.0, Color(0.85, 1.0, 0.5, 0.0), Color(0.85, 1.0, 0.5, 0.0), 0, 0.0)


## A floating number or word above something, such as damage dealt.
func popup(at: Vector2, text: String, color := Color.WHITE, big := false) -> void:
	var host := _host()
	if host == null:
		return
	var label := FloatingText.new()
	label.setup(text, color, big)
	label.global_position = at
	host.add_child(label)
