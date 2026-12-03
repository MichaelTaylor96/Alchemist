extends Node2D
## Draws a creature's health bar, body temperature and statuses above it.
## Used on the test dummies. The player's are on the HUD instead.

@export var creature: Creature

const BAR_WIDTH := 18.0


func _ready() -> void:
	z_index = 6
	creature.changed.connect(queue_redraw)


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var share := creature.health / creature.max_health
	var bar := Rect2(-BAR_WIDTH / 2.0, 0.0, BAR_WIDTH, 3.0)
	draw_rect(bar, Color(0, 0, 0, 0.7))
	draw_rect(Rect2(bar.position, Vector2(BAR_WIDTH * share, 3.0)), Color(0.85, 0.2, 0.2) if share < 0.35 else Color(0.3, 0.85, 0.35))
	_text(font, Vector2(-BAR_WIDTH / 2.0, -2.0), Heat.format(creature.body_temperature), Color.WHITE)
	var x := -BAR_WIDTH / 2.0
	for kind in creature.statuses:
		_text(font, Vector2(x, 12.0), Status.name_of(kind), Status.color_of(kind))
		x += 30.0


func _text(font: Font, at: Vector2, text: String, color: Color) -> void:
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, 3, Color.BLACK)
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, color)
