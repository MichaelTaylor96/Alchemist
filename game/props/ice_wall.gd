class_name IceWall
extends StaticBody2D
## A wall of old ice. It keeps its own tile frozen. Heat in the tiles around
## it wears it down (the warmer they are, the faster), and when it's gone it
## leaves a puddle of Brine behind.

const COLD := -18.0
## Neighbouring tiles warmer than this melt it.
const MELT_ABOVE := 25.0
## Ice lost per second per °C above MELT_ABOVE. It starts with 1.
const MELT_RATE := 0.0035

var ice := 1.0
var _sprite: Sprite2D
var _grid: WorldGrid
var _point: Vector2
var _light: PointLight2D


func _ready() -> void:
	_sprite = Sprite2D.new()
	_sprite.texture = load("res://assets/art/props/ice_%d.png" % (randi() % 4))
	_sprite.offset = Vector2(0, -11)
	var mat := CanvasItemMaterial.new()
	_sprite.material = mat
	add_child(_sprite)
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(16, 14)
	shape.shape = rect
	shape.position = Vector2(0, -7)
	add_child(shape)
	_light = Fx.make_light(Color(0.5, 0.75, 1.0), 40.0, 0.6)
	_light.position = Vector2(0, -10)
	add_child(_light)
	_grid = get_tree().get_first_node_in_group("world_grid")
	_point = global_position + Vector2(0, -6)
	_grid.hold.call_deferred(_point, COLD)


func _physics_process(delta: float) -> void:
	if randf() < delta * 1.5:
		Fx.burst(&"frost", global_position + Vector2(randf_range(-7, 7), randf_range(-18, -2)))
	var warmest := -INF
	for d in [Vector2(-16, 0), Vector2(16, 0), Vector2(0, -16), Vector2(0, 16)]:
		warmest = maxf(warmest, _grid.temperature_at(_point + d))
	if warmest > MELT_ABOVE:
		ice -= (warmest - MELT_ABOVE) * MELT_RATE * delta
		if randf() < delta * 12.0:
			Fx.burst(&"steam", global_position + Vector2(randf_range(-6, 6), -8))
		_sprite.scale = Vector2(1.0, 0.45 + 0.55 * clampf(ice, 0.0, 1.0))
		_sprite.modulate.a = 0.6 + 0.4 * ice
	if ice <= 0.0:
		_melt()


func _melt() -> void:
	set_physics_process(false)
	_grid.release(_point)
	var spills: Spills = get_tree().get_first_node_in_group("spills")
	if spills:
		spills.add(global_position + Vector2(0, -4), {load("res://data/ingredients/brine.tres"): 45.0}, 1.4, Levels.at(1.0))
	Fx.burst(&"splash", global_position + Vector2(0, -6), Color(0.6, 0.85, 1.0), 1.5)
	Sfx.play(&"ice_crack", global_position)
	if not Game.has_flag(&"ice_melted"):
		Game.set_flag(&"ice_melted")
		Game.notify("The ice gives way, leaving salt water behind", Color(0.7, 0.9, 1.0))
	queue_free()
