extends CanvasLayer
## The in-game HUD: health vial and body thermometer (top left), status
## chips, the flask belt (bottom), the pouch, the use prompt over whatever
## you're next to, messages, lore pages and the boss's health bar.

## The player's VesselHands, set by the level (or the room scene).
@export var hands: VesselHands
## The player's Creature, set by the level (or the room scene).
@export var creature: Creature

const SMALL := UiTheme.SMALL_FONT
const BODY := UiTheme.BODY_FONT
const TITLE := UiTheme.TITLE_FONT

var _toasts: Array = []      # [text, color, age]
var _lore_open := false
var _lore: PanelContainer
var _lore_title: Label
var _lore_body: Label
var _canvas: Control
var _shown_health := 1.0
var _lag_health := 1.0
var _t := 0.0
var _boss: Enemy
var _boss_shown := 0.0
var _hint_age := 0.0
var _complete: Control


func _ready() -> void:
	layer = 110
	process_mode = Node.PROCESS_MODE_ALWAYS
	$VesselHotbar.bind(hands)
	_canvas = Control.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_hud)
	add_child(_canvas)
	move_child(_canvas, 0)
	_build_lore_panel()
	Game.toast.connect(_on_toast)
	Game.lore_found.connect(_show_lore)
	Game.flag_set.connect(_on_flag)
	if Game.in_chapter:
		_hint_age = 0.0
	else:
		_hint_age = 999.0


func _build_lore_panel() -> void:
	_lore = PanelContainer.new()
	_lore.theme = UiTheme.get_theme()
	var paper := UiTheme.panel_box(Color(0.86, 0.78, 0.6, 0.97), Color(0.35, 0.22, 0.12), 2)
	paper.content_margin_left = 18
	paper.content_margin_right = 18
	paper.content_margin_top = 12
	paper.content_margin_bottom = 12
	_lore.add_theme_stylebox_override("panel", paper)
	_lore.position = Vector2(150, 50)
	_lore.custom_minimum_size = Vector2(340, 0)
	_lore.size = Vector2(340, 240)
	_lore.visible = false
	add_child(_lore)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	_lore.add_child(box)
	_lore_title = Label.new()
	_lore_title.add_theme_font_override("font", TITLE)
	_lore_title.add_theme_font_size_override("font_size", 24)
	_lore_title.add_theme_color_override("font_color", Color(0.3, 0.12, 0.06))
	_lore_title.add_theme_constant_override("outline_size", 0)
	_lore_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_lore_title)
	_lore_body = Label.new()
	_lore_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lore_body.custom_minimum_size = Vector2(300, 0)
	_lore_body.add_theme_font_size_override("font_size", 11)
	_lore_body.add_theme_color_override("font_color", Color(0.18, 0.1, 0.06))
	_lore_body.add_theme_constant_override("outline_size", 0)
	_lore_body.add_theme_constant_override("line_spacing", 1)
	box.add_child(_lore_body)
	var close := Label.new()
	close.text = "[E] close"
	close.add_theme_font_override("font", SMALL)
	close.add_theme_font_size_override("font_size", 8)
	close.add_theme_color_override("font_color", Color(0.4, 0.25, 0.15))
	close.add_theme_constant_override("outline_size", 0)
	close.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	box.add_child(close)


func _show_lore(title: String, body: String) -> void:
	_lore_title.text = title
	_lore_body.text = body
	_lore.reset_size()
	_lore.position = (Vector2(640, 360) - _lore.size) / 2.0
	_lore.visible = true
	_lore.scale = Vector2(0.9, 0.9)
	_lore.pivot_offset = _lore.size / 2.0
	var tw := create_tween()
	tw.tween_property(_lore, "scale", Vector2.ONE, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_lore_open = true
	get_tree().paused = true


func _unhandled_input(event: InputEvent) -> void:
	if _lore_open and (event.is_action_pressed("interact") or event.is_action_pressed("pause") or (event is InputEventMouseButton and event.pressed)):
		_lore_open = false
		_lore.visible = false
		get_tree().paused = false
		Sfx.ui(&"page", -6.0)
		get_viewport().set_input_as_handled()


func _on_toast(text: String, color: Color) -> void:
	_toasts.append([text, color, 0.0])
	if _toasts.size() > 4:
		_toasts.pop_front()


func _on_flag(flag: StringName) -> void:
	if flag == &"warden_awake":
		for e in get_tree().get_nodes_in_group("enemies"):
			if e.kind == Enemy.Kind.WARDEN:
				_boss = e
		Sfx.music(&"music_boss", -6.0)
	elif flag == &"warden_slain":
		_boss = null
		Sfx.music(&"music_gloamwood")
	elif flag == &"chapter_complete":
		_show_complete()


func _process(delta: float) -> void:
	_t += delta
	_hint_age += delta
	for t in _toasts:
		t[2] += delta
	_toasts = _toasts.filter(func(t): return t[2] < 4.5)
	if creature:
		var share := creature.health / creature.max_health
		_shown_health = move_toward(_shown_health, share, delta * 2.0)
		_lag_health = move_toward(_lag_health, share, delta * (0.4 if _lag_health > share else 3.0))
		Fx.danger = clampf((0.35 - share) / 0.35, 0.0, 1.0) if Game.in_chapter else 0.0
	if is_instance_valid(_boss):
		_boss_shown = move_toward(_boss_shown, _boss.health_share(), delta)
	_canvas.queue_redraw()
	$VesselHotbar.queue_redraw()


# ---------------------------------------------------------------- drawing

func _text(at: Vector2, text: String, size: int, color: Color, font: Font = SMALL, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0, outline := 3) -> void:
	if outline > 0:
		_canvas.draw_string_outline(font, at, text, align, width, size, outline, Color(0.02, 0.01, 0.03, color.a))
	_canvas.draw_string(font, at, text, align, width, size, color)


func _draw_hud() -> void:
	if creature == null:
		return
	_draw_vitals()
	_draw_pouch()
	_draw_prompt()
	_draw_toasts()
	_draw_boss()
	if _hint_age < 14.0 and Game.in_chapter:
		var a := clampf(14.0 - _hint_age, 0.0, 1.0) * clampf(_hint_age - 1.0, 0.0, 1.0)
		var lines := UiTheme.CONTROLS_TEXT.split("\n")
		for i in lines.size():
			_text(Vector2(0, 250 + i * 10), lines[i], 8, Color(0.9, 0.85, 0.7, a * 0.9), SMALL, HORIZONTAL_ALIGNMENT_CENTER, 640)


func _draw_vitals() -> void:
	var c := _canvas
	var origin := Vector2(10, 10)
	# Health: a long glass vial of red liquid with a white "lag" bar showing
	# damage just taken.
	var w := 104.0
	var h := 9.0
	var r := Rect2(origin + Vector2(14, 2), Vector2(w, h))
	c.draw_rect(r.grow(2), Color(0.05, 0.03, 0.06, 0.9))
	c.draw_rect(r.grow(1), Color(0.55, 0.42, 0.25))
	c.draw_rect(r, Color(0.12, 0.04, 0.06))
	c.draw_rect(Rect2(r.position, Vector2(w * _lag_health, h)), Color(0.95, 0.85, 0.75))
	var fill := Rect2(r.position, Vector2(w * _shown_health, h))
	var red := Color(0.78, 0.12, 0.16) if _shown_health > 0.3 else Color(0.95, 0.2, 0.2).lerp(Color(1, 0.6, 0.5), 0.5 + 0.5 * sin(_t * 8.0))
	c.draw_rect(fill, red)
	c.draw_rect(Rect2(fill.position, Vector2(fill.size.x, 2)), red.lightened(0.35))
	# bubbles drifting along the vial
	for i in 4:
		var bx := fmod(_t * (8.0 + i * 3.0) + i * 31.0, maxf(fill.size.x, 1.0))
		c.draw_rect(Rect2(r.position + Vector2(bx, 3 + (i % 3) * 2), Vector2.ONE), Color(1, 0.7, 0.7, 0.6))
	c.draw_rect(Rect2(r.position + Vector2(0, 1), Vector2(w, 1)), Color(1, 1, 1, 0.12))
	# heart emblem
	_heart(origin + Vector2(6, 6))
	_text(r.position + Vector2(w + 6, 8), "%d" % ceili(creature.health), 8, UiTheme.INK)
	# Body temperature: a small thermometer, cold blue to hot red.
	var tr := Rect2(origin + Vector2(14, 16), Vector2(64, 3))
	c.draw_rect(tr.grow(1), Color(0.05, 0.03, 0.06, 0.9))
	for i in int(tr.size.x):
		var k := i / tr.size.x
		var col := Color(0.35, 0.6, 1.0).lerp(Color(0.95, 0.9, 0.8), clampf(k * 2.0, 0.0, 1.0)).lerp(Color(1.0, 0.35, 0.1), clampf(k * 2.0 - 1.0, 0.0, 1.0))
		c.draw_rect(Rect2(tr.position + Vector2(i, 0), Vector2(1, 3)), Color(col, 0.75))
	var tk := clampf((creature.body_temperature + 10.0) / 90.0, 0.0, 1.0)
	var mx := tr.position.x + tk * tr.size.x
	c.draw_rect(Rect2(mx - 1, tr.position.y - 2, 2, 7), Color.WHITE)
	_text(tr.end + Vector2(5, 2), Heat.format(creature.body_temperature), 8, Color(0.85, 0.8, 0.75))
	# Status chips.
	var x := origin.x + 14
	for kind in creature.statuses:
		var name := Status.name_of(kind)
		var col := Status.color_of(kind)
		var tw := SMALL.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x + 8
		var chip := Rect2(Vector2(x, origin.y + 25), Vector2(tw, 11))
		c.draw_rect(chip, Color(col.darkened(0.7), 0.85))
		c.draw_rect(chip, col, false, 1.0)
		_text(chip.position + Vector2(4, 8), name, 8, col, SMALL, HORIZONTAL_ALIGNMENT_LEFT, -1, 0)
		x += tw + 3


func _heart(at: Vector2) -> void:
	var beat := 1.0 + (0.12 * maxf(0.0, sin(_t * (8.0 if _shown_health < 0.3 else 4.0))))
	var pts := PackedVector2Array()
	for i in 24:
		var a := i / 24.0 * TAU
		var hx := 16.0 * pow(sin(a), 3)
		var hy := -(13.0 * cos(a) - 5.0 * cos(2 * a) - 2.0 * cos(3 * a) - cos(4 * a))
		pts.append(at + Vector2(hx, hy) * 0.36 * beat)
	_canvas.draw_colored_polygon(pts, Color(0.05, 0.02, 0.04))
	var inner := PackedVector2Array()
	for p in pts:
		inner.append(at + (p - at) * 0.72)
	_canvas.draw_colored_polygon(inner, Color(0.85, 0.15, 0.2))
	_canvas.draw_rect(Rect2(at + Vector2(-3, -3), Vector2(2, 1)), Color(1, 0.7, 0.7))


func _draw_pouch() -> void:
	if hands == null:
		return
	var inv := hands.inventory
	var y := 330.0
	var x := 10.0
	var keys := inv.ingredients.keys()
	keys.sort_custom(func(a, b): return a.display_name < b.display_name)
	_text(Vector2(x, y - keys.size() * 10 - 4), "POUCH", 8, Color(0.75, 0.6, 0.4, 0.9))
	for i in keys.size():
		var ing: Ingredient = keys[i]
		var py := y - (keys.size() - 1 - i) * 10
		_canvas.draw_circle(Vector2(x + 3, py - 3), 3.0, Color(0.02, 0.02, 0.03))
		_canvas.draw_circle(Vector2(x + 3, py - 3), 2.0, ing.color)
		_text(Vector2(x + 9, py), "%s %s" % [ing.display_name, Volume.format(inv.ingredients[ing])], 8, Color(0.85, 0.82, 0.75, 0.9))


func _draw_prompt() -> void:
	var player := get_tree().get_first_node_in_group("player") as Player
	if player == null or player.focus == null or _lore_open:
		return
	var it := player.focus
	var screen := it.get_global_transform_with_canvas() * Vector2(0, -26)
	var label := it.prompt()
	var tw := BODY.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	var bob := sin(_t * 4.0) * 1.0
	var box := Rect2(screen + Vector2(-tw / 2.0 - 4, -12 + bob), Vector2(tw + 22, 15))
	_canvas.draw_rect(box, Color(0.06, 0.04, 0.08, 0.85))
	_canvas.draw_rect(box, Color(UiTheme.GOLD, 0.8), false, 1.0)
	var key := Rect2(box.position + Vector2(3, 3), Vector2(10, 9))
	_canvas.draw_rect(key, UiTheme.GOLD)
	_text(key.position + Vector2(2, 8), "E", 8, Color(0.1, 0.05, 0.05), SMALL, HORIZONTAL_ALIGNMENT_LEFT, -1, 0)
	_text(box.position + Vector2(16, 11), label, 11, UiTheme.INK, BODY)


func _draw_toasts() -> void:
	for i in _toasts.size():
		var t: Array = _toasts[_toasts.size() - 1 - i]
		var age: float = t[2]
		var a := clampf(age * 4.0, 0.0, 1.0) * clampf((4.5 - age) * 1.5, 0.0, 1.0)
		var y := 52.0 + i * 15.0 - (1.0 - clampf(age * 4.0, 0.0, 1.0)) * 6.0
		_text(Vector2(0, y), t[0], 11, Color(t[1], a), BODY, HORIZONTAL_ALIGNMENT_CENTER, 640)


func _draw_boss() -> void:
	if not is_instance_valid(_boss):
		return
	var w := 300.0
	var r := Rect2(Vector2(320 - w / 2.0, 30), Vector2(w, 5))
	_text(Vector2(0, 25), "THE ROOTWARDEN", 16, Color(0.95, 0.85, 0.65), TITLE, HORIZONTAL_ALIGNMENT_CENTER, 640)
	_canvas.draw_rect(r.grow(2), Color(0.04, 0.03, 0.05, 0.9))
	_canvas.draw_rect(r.grow(1), Color(0.5, 0.38, 0.22))
	_canvas.draw_rect(r, Color(0.1, 0.05, 0.05))
	_canvas.draw_rect(Rect2(r.position, Vector2(w * _boss_shown, 5)), Color(0.95, 0.85, 0.7))
	_canvas.draw_rect(Rect2(r.position, Vector2(w * _boss.health_share(), 5)), Color(0.7, 0.2, 0.12))


# ---------------------------------------------------------------- ending

func _show_complete() -> void:
	await get_tree().create_timer(1.5).timeout
	_complete = ChapterComplete.new()
	add_child(_complete)
