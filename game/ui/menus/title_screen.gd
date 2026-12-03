extends Control
## The title screen: a slow alchemical vortex behind the logo, embers rising
## and a menu.

const TITLE := UiTheme.TITLE_FONT
const SMALL := UiTheme.SMALL_FONT

var _t := 0.0
var _embers: Array = []
var _menu: VBoxContainer


func _ready() -> void:
	theme = UiTheme.get_theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://game/ui/menus/title_bg.gdshader")
	bg.material = mat
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var deco := Control.new()
	deco.set_anchors_preset(Control.PRESET_FULL_RECT)
	deco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	deco.draw.connect(_draw_deco.bind(deco))
	deco.name = "Deco"
	add_child(deco)
	_menu = VBoxContainer.new()
	_menu.position = Vector2(250, 228)
	_menu.custom_minimum_size = Vector2(140, 0)
	_menu.add_theme_constant_override("separation", 5)
	add_child(_menu)
	for item in [["Begin the Journey", _begin], ["Alchemy Sandbox", _sandbox], ["Quit", _quit]]:
		var b := Button.new()
		b.text = item[0]
		b.pressed.connect(item[1])
		b.mouse_entered.connect(func(): Sfx.ui(&"tick", -8.0))
		_menu.add_child(b)
	_menu.get_child(0).grab_focus()
	_menu.modulate.a = 0.0
	create_tween().tween_property(_menu, "modulate:a", 1.0, 1.2).set_delay(0.8)
	Sfx.music(&"music_title", -6.0)
	Fx.set_post_enabled(true)


func _process(delta: float) -> void:
	_t += delta
	if randf() < delta * 14.0:
		_embers.append([Vector2(randf_range(0, 640), 370), Vector2(randf_range(-6, 6), randf_range(-28, -12)), randf_range(4.0, 9.0), randf()])
	for e in _embers:
		e[0] += (e[1] + Vector2(sin(_t * 1.3 + e[3] * 9.0) * 6.0, 0)) * delta
		e[2] -= delta
	_embers = _embers.filter(func(e): return e[2] > 0.0)
	get_node("Deco").queue_redraw()


func _draw_deco(c: Control) -> void:
	# Embers.
	for e in _embers:
		var a := clampf(e[2] / 2.0, 0.0, 1.0)
		c.draw_rect(Rect2(e[0].round(), Vector2.ONE), Color(1.0, 0.7 + 0.3 * e[3], 0.3, a))
		c.draw_circle(e[0], 2.0, Color(1.0, 0.5, 0.15, 0.08 * a))
	# Arcane circle behind the logo, slowly turning.
	var center := Vector2(320, 118)
	var gold := Color(0.86, 0.68, 0.32, 0.35)
	c.draw_arc(center, 78, 0, TAU, 96, gold, 1.0)
	c.draw_arc(center, 72, 0, TAU, 96, Color(gold, 0.2), 1.0)
	for i in 7:
		var a1 := _t * 0.1 + i * TAU / 7.0
		var a2 := _t * 0.1 + (i + 3) * TAU / 7.0
		c.draw_line(center + Vector2.from_angle(a1) * 72, center + Vector2.from_angle(a2) * 72, Color(gold, 0.18), 1.0)
		var p := center + Vector2.from_angle(a1) * 78
		c.draw_circle(p, 3.0, Color(0.05, 0.03, 0.06))
		c.draw_arc(p, 3.0, 0, TAU, 12, gold, 1.0)
	# Logo.
	var glow := 0.75 + 0.25 * sin(_t * 1.5)
	var title := "ALCHEMIST"
	var size := 64
	var tw := TITLE.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var at := Vector2(320 - tw / 2.0, 138)
	for o in [Vector2(0, 3), Vector2(0, 2)]:
		c.draw_string(TITLE, at + o, title, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(0.15, 0.05, 0.03, 0.9))
	c.draw_string_outline(TITLE, at, title, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 6, Color(0.05, 0.02, 0.04))
	c.draw_string(TITLE, at, title, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(0.98, 0.82, 0.48).lerp(Color(1, 0.95, 0.8), glow * 0.3))
	var sub := "CHAPTER I  ·  THE GLOAMWOOD"
	c.draw_string_outline(SMALL, Vector2(0, 162), sub, HORIZONTAL_ALIGNMENT_CENTER, 640, 8, 3, Color(0.02, 0.01, 0.03))
	c.draw_string(SMALL, Vector2(0, 162), sub, HORIZONTAL_ALIGNMENT_CENTER, 640, 8, Color(0.8, 0.7, 0.55))
	var tag := "In search of the Elixir of Life"
	c.draw_string(UiTheme.BODY_FONT, Vector2(0, 182), tag, HORIZONTAL_ALIGNMENT_CENTER, 640, 11, Color(0.75, 0.68, 0.6, 0.8))
	c.draw_string(SMALL, Vector2(0, 352), "A free-rein showcase build  ·  all art and sound are procedural placeholders", HORIZONTAL_ALIGNMENT_CENTER, 640, 8, Color(0.6, 0.55, 0.5, 0.5))


func _begin() -> void:
	Sfx.ui(&"start")
	Game.new_chapter()
	Game.goto(Game.CHAPTER_SCENE, 1.0)


func _sandbox() -> void:
	Sfx.ui(&"click")
	Game.goto(Game.SANDBOX_SCENE)


func _quit() -> void:
	get_tree().quit()
