class_name ChapterComplete
extends Control
## The end-of-chapter card: what you found and how it went.

var _t := 0.0


func _ready() -> void:
	theme = UiTheme.get_theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	Game.in_chapter = false
	Sfx.music(&"music_title", -6.0)
	var b := Button.new()
	b.text = "Return to the title"
	b.position = Vector2(250, 300)
	b.custom_minimum_size = Vector2(140, 0)
	b.pressed.connect(func(): Game.goto(Game.TITLE_SCENE, 1.0))
	b.modulate.a = 0.0
	add_child(b)
	create_tween().tween_property(b, "modulate:a", 1.0, 0.8).set_delay(2.0)


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var a := clampf(_t, 0.0, 1.0)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.01, 0.03, 0.85 * a))
	var f := UiTheme.TITLE_FONT
	var s := UiTheme.SMALL_FONT
	var b := UiTheme.BODY_FONT
	var gold := Color(0.98, 0.82, 0.48, clampf(_t - 0.3, 0.0, 1.0))
	draw_string_outline(f, Vector2(0, 92), "CHAPTER COMPLETE", HORIZONTAL_ALIGNMENT_CENTER, 640, 40, 6, Color(0.05, 0.02, 0.04, gold.a))
	draw_string(f, Vector2(0, 92), "CHAPTER COMPLETE", HORIZONTAL_ALIGNMENT_CENTER, 640, 40, gold)
	var ink := Color(0.9, 0.85, 0.75, clampf(_t - 0.8, 0.0, 1.0))
	draw_string(b, Vector2(0, 118), "The Phoenix Ember is yours. One of seven.", HORIZONTAL_ALIGNMENT_CENTER, 640, 12, ink)
	var st: Dictionary = Game.stats
	var lines := [
		["Time", "%d:%02d" % [int(st.time) / 60, int(st.time) % 60]],
		["Creatures slain", str(st.slain)],
		["Flasks thrown", str(st.thrown)],
		["Materials gathered", str(st.harvested)],
		["Pages read", "%d / 3" % Game.lore.size()],
		["Times fallen", str(st.deaths)],
	]
	for i in lines.size():
		var y := 150 + i * 18
		var la := clampf(_t - 1.0 - i * 0.15, 0.0, 1.0)
		draw_string(s, Vector2(200, y), lines[i][0].to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.75, 0.6, 0.4, la))
		draw_string(b, Vector2(200, y), lines[i][1], HORIZONTAL_ALIGNMENT_RIGHT, 240, 12, Color(0.95, 0.9, 0.8, la))
	draw_string(s, Vector2(0, 280), "To be continued in the Sunken Fen...", HORIZONTAL_ALIGNMENT_CENTER, 640, 8, Color(0.7, 0.65, 0.6, clampf(_t - 2.0, 0.0, 1.0) * 0.8))
