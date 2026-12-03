class_name RuneDoor
extends StaticBody2D
## A two-tile stone gate. It sinks into the floor when its copper plate is
## charged (see CopperPlate), and stays open.

var _sprite: Sprite2D
var _light: PointLight2D
var _opening := -1.0


func _ready() -> void:
	_sprite = Sprite2D.new()
	_sprite.texture = load("res://assets/art/props/rune_door.png")
	_sprite.hframes = 6
	_sprite.offset = Vector2(0, -20)
	add_child(_sprite)
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(32, 14)
	shape.shape = rect
	shape.position = Vector2(0, -7)
	add_child(shape)
	_light = Fx.make_light(Color(0.7, 0.45, 1.0), 60.0, 0.9)
	_light.position = Vector2(0, -20)
	add_child(_light)
	Game.flag_set.connect(func(f): if f == &"door_open": _open())
	if Game.has_flag(&"door_open"):
		_sprite.frame = 5
		collision_layer = 0
		_light.visible = false


func _open() -> void:
	_opening = 0.0
	Sfx.play(&"door", global_position)
	Fx.shake(0.5)
	Fx.light_flash(global_position + Vector2(0, -20), Color(0.8, 0.5, 1.0), 140.0, 2.0, 0.8)
	Game.notify("The rune gate grinds open", Color(0.85, 0.7, 1.0))


func _process(delta: float) -> void:
	if _opening < 0.0:
		_light.energy = 0.8 + 0.2 * sin(Time.get_ticks_msec() * 0.003)
		return
	_opening += delta * 0.6
	_sprite.frame = mini(5, int(_opening * 6.0))
	_sprite.position.x = randf_range(-1, 1) if _opening < 1.0 else 0.0
	if randf() < delta * 30.0 and _opening < 1.0:
		Fx.burst(&"dust", global_position + Vector2(randf_range(-14, 14), 0), Color.WHITE, 1.5)
	if _opening >= 1.0:
		collision_layer = 0
		_light.visible = false
		set_process(false)
