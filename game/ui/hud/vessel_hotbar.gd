extends Control
## The flask belt at the bottom of the screen. Each slot shows its flask with
## the liquid's colour and level; the selected one is raised and outlined in
## gold, with its contents named above the belt.

var hands: VesselHands

const SLOT := Vector2(24, 30)
const GAP := 4.0
const GLASS := Color(0.85, 0.92, 1.0, 0.9)
const SMALL := preload("res://assets/fonts/Silkscreen-Regular.ttf")

var _raise: Array[float] = [0, 0, 0, 0, 0, 0, 0, 0]


## Called by the HUD to tell the belt whose vessels to show.
func bind(player_hands: VesselHands) -> void:
	hands = player_hands
	hands.inventory.changed.connect(queue_redraw)
	hands.selection_changed.connect(func(_i): queue_redraw())
	queue_redraw()


func _process(delta: float) -> void:
	if hands == null:
		return
	for i in _raise.size():
		var want := 1.0 if i == hands.selected_index else 0.0
		_raise[i] = move_toward(_raise[i], want, delta * 8.0)


func _draw() -> void:
	if hands == null:
		return
	var vessels := hands.inventory.vessels
	if vessels.is_empty():
		_label(Vector2(0, SLOT.y / 2.0), "No flasks. Rest at a campfire.", Color(1, 0.8, 0.7, 0.8))
		return
	var width := vessels.size() * SLOT.x + (vessels.size() - 1) * GAP
	var x := (size.x - width) / 2.0
	var t := Time.get_ticks_msec() / 1000.0
	for i in vessels.size():
		var lift := _raise[i] * 4.0
		var slot := Rect2(Vector2(x, 4 - lift), SLOT)
		var selected := i == hands.selected_index
		draw_rect(slot.grow(1), Color(0.03, 0.02, 0.04, 0.85))
		draw_rect(slot, Color(0.1, 0.07, 0.12, 0.85))
		draw_rect(slot, Color(0.86, 0.68, 0.32) if selected else Color(0.4, 0.32, 0.22), false, 1.0)
		_flask(slot.grow(-4), vessels[i], t + i)
		_num(slot.position + Vector2(2, 7), str(i + 1), Color(0.86, 0.68, 0.32) if selected else Color(0.6, 0.55, 0.5))
		x += SLOT.x + GAP
	var v := hands.selected()
	if v:
		var text := "Empty flask"
		if not v.is_empty():
			var parts: PackedStringArray = []
			for chamber in v.chambers:
				for ing in chamber.contents:
					parts.append(ing.display_name)
			text = "%s  ·  %s" % [" + ".join(parts), Volume.format(v.total())]
		_label(Vector2(0, -4), text, Color(0.93, 0.88, 0.76))


func _flask(area: Rect2, vessel: Vessel, t: float) -> void:
	var neck := Rect2(area.get_center().x - 2, area.position.y, 4, 5)
	var body := Rect2(area.position.x + 1, area.position.y + 6, area.size.x - 2, area.size.y - 6)
	var level := vessel.total() / maxf(vessel.capacity(), 1.0)
	draw_rect(body, Color(0.05, 0.06, 0.09, 0.9))
	if level > 0.0:
		var c := vessel.mixed_color()
		var top := body.end.y - body.size.y * level
		for px in int(body.size.x):
			var wave := sin(t * 4.0 + px * 0.9) * 0.8
			var y := top + wave
			draw_rect(Rect2(body.position.x + px, y, 1, body.end.y - y), c)
		draw_rect(Rect2(body.position.x, top, body.size.x, 1), c.lightened(0.4))
	draw_rect(body, GLASS, false, 1.0)
	draw_rect(neck, GLASS, false, 1.0)
	draw_rect(Rect2(body.position.x + 2, body.position.y + 2, 1, body.size.y - 5), Color(1, 1, 1, 0.35))


func _num(at: Vector2, text: String, color: Color) -> void:
	draw_string(SMALL, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, color)


func _label(at: Vector2, text: String, color: Color) -> void:
	draw_string_outline(SMALL, at, text, HORIZONTAL_ALIGNMENT_CENTER, size.x, 8, 3, Color(0.02, 0.01, 0.03))
	draw_string(SMALL, at, text, HORIZONTAL_ALIGNMENT_CENTER, size.x, 8, color)
