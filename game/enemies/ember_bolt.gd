class_name EmberBolt
extends Node2D
## A gob of fire spat by a cinder wisp. It hurts and heats whatever it hits,
## and leaves a burst of heat in the ground where it lands, which can light
## spills and brambles.

const SPEED := 120.0
const HEAT := 900.0

var direction := Vector2.RIGHT
var shooter: Node
var _life := 1.6
var _light: PointLight2D


func _ready() -> void:
	z_index = 5
	_light = Fx.make_light(Color(1.0, 0.55, 0.2), 40.0, 1.2)
	add_child(_light)


func _physics_process(delta: float) -> void:
	_life -= delta
	var next := position + direction * SPEED * delta
	var q := PhysicsRayQueryParameters2D.create(global_position, global_position + direction * SPEED * delta)
	if shooter:
		q.exclude = [shooter.get_rid()]
	var hit := get_world_2d().direct_space_state.intersect_ray(q)
	if hit:
		if hit.collider is Player:
			hit.collider.take_hit(8.0, global_position)
			hit.collider.creature.add_body_heat(900.0)
		_burst(hit.position)
		return
	position = next
	if randf() < 0.8:
		Fx.burst(&"fire", global_position, Color.WHITE, 0.5)
	if _life <= 0.0:
		_burst(global_position)


func _burst(at: Vector2) -> void:
	var grid: WorldGrid = get_tree().get_first_node_in_group("world_grid")
	if grid:
		grid.add_heat(at, HEAT)
	Fx.burst(&"explosion", at, Color.WHITE, 0.25)
	Fx.light_flash(at, Color(1.0, 0.6, 0.25), 60.0, 1.2, 0.25)
	Sfx.play(&"fire_hit", at, -4.0)
	queue_free()


func _draw() -> void:
	draw_circle(Vector2.ZERO, 3.0, Color(1.0, 0.6, 0.2))
	draw_circle(Vector2.ZERO, 1.6, Color(1.0, 0.95, 0.7))


func _process(_d: float) -> void:
	queue_redraw()
