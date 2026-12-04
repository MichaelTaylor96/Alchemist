extends CanvasLayer
## F3 shows a small performance readout in the top-right corner: frames per
## second, the worst frame of the last second, how long scripts and physics
## took, draw calls, node count, lights, particles and the time scale. Fx
## adds it, so it works in every scene.

var _label: Label
var _worst := 0.0
var _worst_shown := 0.0
var _since := 0.0


func _ready() -> void:
	layer = 125
	process_mode = Node.PROCESS_MODE_ALWAYS
	_label = Label.new()
	_label.position = Vector2(462, 4)
	_label.size = Vector2(174, 120)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_label.add_theme_font_size_override("font_size", 8)
	_label.add_theme_color_override("font_color", Color(0.85, 1.0, 0.8))
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 3)
	add_child(_label)
	visible = false


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F3:
		visible = not visible
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.001)
	_worst = maxf(_worst, real)
	_since += real
	if _since >= 1.0:
		_worst_shown = _worst
		_worst = 0.0
		_since = 0.0
	if not visible:
		return
	var lights := 0
	var shadows := 0
	for l: PointLight2D in get_tree().get_nodes_in_group("shadow_lights"):
		if l.shadow_enabled:
			shadows += 1
	var scene := get_tree().current_scene
	if scene:
		lights = scene.find_children("*", "PointLight2D", true, false).size()
	var parts := 0
	if is_instance_valid(Fx._world_add):
		parts = Fx._world_add.pos.size() + Fx._world_mix.pos.size()
	_label.text = "%d fps  (worst %.0f ms)\nscripts %.1f ms  physics %.1f ms\ndraw calls %d  nodes %d\nlights %d  shadows %d  particles %d\ntime scale %.2f" % [
		Engine.get_frames_per_second(), _worst_shown * 1000.0,
		Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
		Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		lights, shadows, parts, Engine.time_scale]
