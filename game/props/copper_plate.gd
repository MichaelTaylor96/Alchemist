class_name CopperPlate
extends Node2D
## A copper plate set in the floor. When the charge in its tile rises above
## OPEN_AT, it opens the rune gate. A puddle of something conductive running
## up to it carries a spark in.

const OPEN_AT := 8.0

var _grid: WorldGrid
var _light: PointLight2D


func _ready() -> void:
	# Copper conducts, so a puddle touching the plate's tile wires it up.
	add_to_group("conductors")
	z_index = -4
	var s := Sprite2D.new()
	s.texture = load("res://assets/art/props/plate.png")
	add_child(s)
	_light = Fx.make_light(Color(0.75, 0.5, 1.0), 30.0, 0.5)
	add_child(_light)
	_grid = get_tree().get_first_node_in_group("world_grid")


func _physics_process(_delta: float) -> void:
	if Game.has_flag(&"door_open"):
		_light.color = Color(0.5, 1.0, 0.7)
		set_physics_process(false)
		return
	var charge := _grid.charge_at(global_position)
	_light.energy = 0.5 + charge / 30.0
	if charge > 4.0 and randf() < 0.3:
		Fx.burst(&"spark", global_position, Color.WHITE, 0.4)
	if charge > OPEN_AT:
		Game.set_flag(&"door_open")
		Fx.burst(&"spark", global_position, Color.WHITE, 4.0)
