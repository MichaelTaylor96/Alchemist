class_name Bramble
extends StaticBody2D
## A thorny tangle that blocks the way. It catches fire when its tile gets
## hotter than IGNITE_AT, then burns through its own fuel, holding its tile
## very hot (which can set neighbouring brambles alight), and is gone.
## Warden's thorns don't burn; they wither when the Rootwarden falls.

const IGNITE_AT := 85.0
const BURN_TEMPERATURE := 380.0
## Fuel burnt per second while alight. A bramble starts with 1.
const BURN_RATE := 0.45

var warden_thorn := false
var fuel := 1.0
var burning := false
var _sprite: Sprite2D
var _grid: WorldGrid
var _light: PointLight2D
var _cell_point: Vector2


static func create_warden_thorn() -> Bramble:
	var b := Bramble.new()
	b.warden_thorn = true
	return b


func _ready() -> void:
	_sprite = Sprite2D.new()
	_sprite.texture = load("res://assets/art/props/bramble_%d.png" % (randi() % 4))
	_sprite.offset = Vector2(0, -10)
	_sprite.flip_h = randf() < 0.5
	if warden_thorn:
		_sprite.modulate = Color(0.75, 0.6, 0.85)
	add_child(_sprite)
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(16, 12)
	shape.shape = rect
	shape.position = Vector2(0, -6)
	add_child(shape)
	_grid = get_tree().get_first_node_in_group("world_grid")
	_cell_point = global_position + Vector2(0, -6)
	if warden_thorn:
		Game.flag_set.connect(_on_flag)


func _on_flag(flag: StringName) -> void:
	if flag == &"warden_slain":
		var tw := create_tween()
		tw.tween_interval(randf() * 0.8)
		tw.tween_property(_sprite, "modulate", Color(0.3, 0.2, 0.2, 0.0), 1.2)
		tw.tween_callback(queue_free)
		collision_layer = 0


func _physics_process(delta: float) -> void:
	if warden_thorn or _grid == null:
		return
	if not burning:
		if _grid.temperature_at(_cell_point) > IGNITE_AT:
			_ignite()
		return
	fuel -= BURN_RATE * delta
	_sprite.modulate = Color(1, 1, 1).lerp(Color(0.25, 0.12, 0.08), 1.0 - fuel)
	_light.energy = 1.4 * clampf(fuel * 2.0, 0.0, 1.0) + 0.2 * sin(Time.get_ticks_msec() * 0.03)
	if randf() < delta * 50.0:
		Fx.burst(&"fire", global_position + Vector2(randf_range(-7, 7), randf_range(-16, -2)), Color.WHITE, 1.2)
	if fuel <= 0.0:
		_grid.release(_cell_point)
		Fx.burst(&"death", global_position, Color(1.0, 0.5, 0.2))
		Sfx.play(&"crumble", global_position, -4.0)
		collision_layer = 0
		var tw := create_tween()
		tw.tween_property(self, "modulate:a", 0.0, 0.4)
		tw.tween_callback(queue_free)
		set_physics_process(false)


func _ignite() -> void:
	burning = true
	_grid.hold(_cell_point, BURN_TEMPERATURE)
	_light = Fx.make_light(Color(1.0, 0.55, 0.2), 90.0, 1.4, true)
	_light.position = Vector2(0, -10)
	add_child(_light)
	Sfx.play(&"ignite", global_position, -2.0)
	if not Game.has_flag(&"first_burn"):
		Game.set_flag(&"first_burn")
		Game.notify("The brambles catch!", Color(1.0, 0.7, 0.4))
