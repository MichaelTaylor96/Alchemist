class_name Campfire
extends Interactable
## A camp to rest at. Resting heals you, clears statuses, restocks your
## flasks and makes this the place you wake up after falling. The fire holds
## its tile hot, so it can light things too.

const HEAT := 110.0

var _light: PointLight2D
var _t := 0.0
var _grid: WorldGrid


func _ready() -> void:
	var s := Sprite2D.new()
	s.texture = load("res://assets/art/props/campfire.png")
	s.offset = Vector2(0, -5)
	add_child(s)
	var body := StaticBody2D.new()
	Decoration._box(body, Vector2(12, 6))
	add_child(body)
	_light = Fx.make_light(Color(1.0, 0.6, 0.28), 150.0, 1.25, true)
	_light.position = Vector2(0, -8)
	add_child(_light)
	_grid = get_tree().get_first_node_in_group("world_grid")
	if _grid:
		_grid.hold.call_deferred(global_position + Vector2(0, -4), HEAT)


func prompt() -> String:
	return "Rest"


func interact(player: Player) -> void:
	Sfx.ui(&"rest")
	Game.checkpoint = global_position + Vector2(0, 14)
	Game.blink(func():
		player.rest()
		Game.notify("You rest by the fire. Flasks restocked.", Color(1.0, 0.8, 0.5)))


func _process(delta: float) -> void:
	_t += delta
	_light.energy = 1.2 + 0.15 * sin(_t * 11.0) + 0.1 * sin(_t * 27.0 + 1.0)
	if randf() < delta * 40.0:
		Fx.burst(&"fire", global_position + Vector2(randf_range(-3, 3), -5), Color.WHITE, 1.0)
