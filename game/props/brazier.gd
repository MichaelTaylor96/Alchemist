class_name Brazier
extends StaticBody2D
## A stone fire bowl. Lit ones hold their tile hot and light the area. An
## unlit one catches when its tile gets hotter than IGNITE_AT, for example
## from a splash of burning tincture, and stays lit.

const IGNITE_AT := 90.0
const BURN_TEMPERATURE := 160.0

var lit := false
var _sprite: Sprite2D
var _light: PointLight2D
var _grid: WorldGrid
var _flicker := 0.0


static func create(start_lit: bool) -> Brazier:
	var b := Brazier.new()
	b.lit = start_lit
	return b


func _ready() -> void:
	_sprite = Sprite2D.new()
	_sprite.offset = Vector2(0, -9)
	add_child(_sprite)
	Decoration._box(self, Vector2(12, 6))
	_light = Fx.make_light(Color(1.0, 0.62, 0.3), 120.0, 1.1, true)
	_light.position = Vector2(0, -14)
	add_child(_light)
	_grid = get_tree().get_first_node_in_group("world_grid")
	_apply()


func _apply() -> void:
	_sprite.texture = load("res://assets/art/props/brazier.png" if lit else "res://assets/art/props/brazier_cold.png")
	_light.visible = lit
	if lit and _grid:
		_grid.hold.call_deferred(global_position + Vector2(0, -4), BURN_TEMPERATURE)


func _process(delta: float) -> void:
	if not lit:
		if _grid and _grid.temperature_at(global_position + Vector2(0, -4)) > IGNITE_AT:
			lit = true
			_apply()
			Fx.burst(&"explosion", global_position + Vector2(0, -12), Color.WHITE, 0.3)
			Fx.light_flash(global_position, Color(1, 0.7, 0.3), 160.0, 1.5)
			Sfx.play(&"ignite", global_position)
			Game.notify("A brazier flares to life")
		return
	_flicker += delta
	_light.energy = 1.0 + 0.12 * sin(_flicker * 13.0) + 0.08 * sin(_flicker * 31.0)
	if randf() < delta * 30.0:
		Fx.burst(&"fire", global_position + Vector2(0, -14), Color.WHITE, 0.6)
