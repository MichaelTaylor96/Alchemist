extends Control
## The row of vessel slots at the bottom of the screen. Each slot shows a
## little flask filled with its mixed color, and the selected slot is outlined.

var hands: VesselHands

const SLOT := Vector2(26, 34)
const GAP := 6.0
const GLASS := Color(0.85, 0.92, 1.0, 0.9)


## Called by the HUD to tell the hotbar whose vessels to show.
func bind(player_hands: VesselHands) -> void:
	hands = player_hands
	hands.inventory.changed.connect(queue_redraw)
	hands.selection_changed.connect(func(_i): queue_redraw())
	queue_redraw()


func _draw() -> void:
	if hands == null:
		return
	var vessels := hands.inventory.vessels
	var font := get_theme_default_font()
	if vessels.is_empty():
		draw_string(font, Vector2(0, SLOT.y / 2.0), "No vessels", HORIZONTAL_ALIGNMENT_CENTER, size.x, 8, Color(1, 1, 1, 0.6))
		return
	var width := vessels.size() * SLOT.x + (vessels.size() - 1) * GAP
	var x := (size.x - width) / 2.0
	for i in vessels.size():
		var slot := Rect2(Vector2(x, 0), SLOT)
		var selected := i == hands.selected_index
		draw_rect(slot, Color(0, 0, 0, 0.55))
		draw_rect(slot, Color(1, 1, 0.6) if selected else Color(1, 1, 1, 0.3), false, 1.0)
		_draw_mini_flask(slot.grow(-5), vessels[i])
		draw_string(font, slot.position + Vector2(2, 9), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 8)
		x += SLOT.x + GAP


func _draw_mini_flask(area: Rect2, vessel: Vessel) -> void:
	var body := Rect2(area.position + Vector2(2, 8), area.size - Vector2(4, 8))
	var level := vessel.total() / vessel.capacity()
	var fill := Rect2(body.position.x, body.end.y - body.size.y * level, body.size.x, body.size.y * level)
	draw_rect(fill, vessel.mixed_color())
	draw_rect(body, GLASS, false, 1.0)
	draw_rect(Rect2(area.get_center().x - 2, area.position.y + 3, 4, 5), GLASS, false, 1.0)
