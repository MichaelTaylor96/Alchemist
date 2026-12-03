class_name ThrownVessel
extends Node2D
## A vessel flying through the air after a throw. It travels in an arc to its
## target and shatters when it lands, or earlier if it hits a wall or is caught
## in an explosion. Shattering aggravates what was inside.

## Ground speed, in pixels per second.
const SPEED := 180.0
## How long the shatter burst is shown before the node is removed.
const BURST_TIME := 0.35

var vessel: Vessel
var spills: Spills
var _start: Vector2
var _target: Vector2
var _progress := 0.0      # 0 at the hand, 1 at the target
var _duration := 1.0
var _peak := 0.0          # highest point of the arc, in pixels
var _height := 0.0
var _exclude: Array[RID] = []
var _burst := -1.0        # time since shattering, or -1 while flying
var _burst_color := Color.WHITE


## Starts the throw. `thrower` is excluded from wall checks.
func launch(thrown: Vessel, from: Vector2, to: Vector2, spill_layer: Spills, thrower: CollisionObject2D) -> void:
	vessel = thrown
	spills = spill_layer
	_start = from
	_target = to
	position = from
	var distance := from.distance_to(to)
	_duration = maxf(distance / SPEED, 0.15)
	_peak = 8.0 + distance * 0.3
	_exclude = [thrower.get_rid()]
	z_index = 2
	add_to_group("thrown_vessels")


## Breaks the vessel where it is now, if it hasn't already broken.
func shatter() -> void:
	if _burst < 0.0:
		_shatter(position)


func _physics_process(delta: float) -> void:
	if _burst >= 0.0:
		_burst += delta
		queue_redraw()
		if _burst >= BURST_TIME:
			queue_free()
		return
	_progress = minf(_progress + delta / _duration, 1.0)
	var next := _start.lerp(_target, _progress)
	# Did this frame's movement cross a wall?
	var query := PhysicsRayQueryParameters2D.create(position, next)
	query.exclude = _exclude
	var hit := get_world_2d().direct_space_state.intersect_ray(query)
	if hit:
		_shatter(hit.position - (next - position).normalized() * 4.0)
		return
	position = next
	_height = 4.0 * _peak * _progress * (1.0 - _progress)
	queue_redraw()
	if _progress >= 1.0:
		_shatter(position)


func _shatter(at: Vector2) -> void:
	position = at
	_height = 0.0
	_burst_color = vessel.mixed_color() if not vessel.is_empty() else Color(0.85, 0.92, 1.0)
	var temperature := vessel.temperature()
	var contents := vessel.take(vessel.total())
	if not contents.is_empty():
		var reactions: Reactions = get_tree().get_first_node_in_group("reactions")
		for host in spills.add(at, contents, 1.8, temperature):
			if reactions:
				reactions.notify(host, &"aggravated")
	var what := EventLog.describe(contents) if not contents.is_empty() else "it was empty"
	EventLog.add("%s shattered: %s" % [vessel.kind_name(), what])
	_burst = 0.0


func _draw() -> void:
	if _burst >= 0.0:
		# Droplets and glass bits flying outward, fading.
		var t := _burst / BURST_TIME
		for i in 10:
			var dir := Vector2.from_angle(i * TAU / 10.0 + 0.3)
			draw_circle(dir * (4.0 + 18.0 * t) * Vector2(1, 0.6), 1.5, Color(_burst_color, 1.0 - t))
		return
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	draw_circle(Vector2.ZERO, 4.0, Color(0, 0, 0, 0.35))  # shadow
	draw_set_transform(Vector2.ZERO)
	var body := Rect2(-3, -_height - 9, 6, 8)
	var level := vessel.total() / vessel.capacity()
	draw_rect(Rect2(body.position.x, body.end.y - body.size.y * level, body.size.x, body.size.y * level), vessel.mixed_color())
	draw_rect(body, Color(0.85, 0.92, 1.0), false, 1.0)
	draw_rect(Rect2(-1, -_height - 11, 2, 2), Color(0.85, 0.92, 1.0))
