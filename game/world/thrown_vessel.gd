class_name ThrownVessel
extends Node2D
## A vessel flying through the air after a throw. It travels in an arc to its
## target and shatters when it lands, or earlier if it hits a wall, a
## creature, or is caught in an explosion. Shattering aggravates what was
## inside.

## Ground speed, in pixels per second.
const SPEED := 200.0
## Damage the glass does to a creature it hits directly.
const IMPACT_DAMAGE := 4.0

var vessel: Vessel
var spills: Spills
var _start: Vector2
var _target: Vector2
var _progress := 0.0      # 0 at the hand, 1 at the target
var _duration := 1.0
var _peak := 0.0          # highest point of the arc, in pixels
var _height := 0.0
var _spin := 0.0
var _exclude: Array[RID] = []
var _done := false
var _light: PointLight2D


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


func _ready() -> void:
	if vessel and not vessel.is_empty():
		_light = Fx.make_light(vessel.mixed_color().lightened(0.3), 24.0, 0.6)
		add_child(_light)


## Breaks the vessel where it is now, if it hasn't already broken.
func shatter() -> void:
	if not _done:
		_shatter(position)


func _physics_process(delta: float) -> void:
	if _done:
		return
	_progress = minf(_progress + delta / _duration, 1.0)
	_spin += delta * 14.0
	var next := _start.lerp(_target, _progress)
	# Did this frame's movement cross a wall or a creature?
	var query := PhysicsRayQueryParameters2D.create(position, next)
	query.exclude = _exclude
	var hit := get_world_2d().direct_space_state.intersect_ray(query)
	if hit:
		var body: Node = hit.collider
		var creature := body.get_node_or_null("Creature") as Creature
		if creature:
			creature.hurt(IMPACT_DAMAGE)
		_shatter(hit.position - (next - position).normalized() * 4.0)
		return
	position = next
	_height = 4.0 * _peak * _progress * (1.0 - _progress)
	if _light:
		_light.position.y = -_height - 5.0
	queue_redraw()
	if _progress >= 1.0:
		_shatter(position)


func _shatter(at: Vector2) -> void:
	_done = true
	position = at
	_height = 0.0
	var color := vessel.mixed_color() if not vessel.is_empty() else Color(0.85, 0.92, 1.0)
	var levels := vessel.levels()
	var amount := vessel.total()
	var contents := vessel.take(amount)
	if not contents.is_empty():
		var reactions: Reactions = get_tree().get_first_node_in_group("reactions")
		for host in spills.add(at, contents, 1.8, levels):
			if reactions:
				reactions.notify(host, &"aggravated")
		Fx.burst(&"splash", at, color, clampf(amount / 50.0, 0.6, 2.0))
		Fx.light_flash(at, color.lightened(0.2), 50.0, 1.0, 0.25)
	var what := EventLog.describe(contents) if not contents.is_empty() else "it was empty"
	EventLog.add("%s shattered: %s" % [vessel.kind_name(), what])
	Fx.burst(&"glass", at)
	Fx.shake(0.12)
	Sfx.play(&"shatter", at)
	queue_free()


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	var shadow_r := 4.0 - _height * 0.03
	draw_circle(Vector2.ZERO, maxf(shadow_r, 1.5), Color(0, 0, 0, 0.35))
	draw_set_transform(Vector2(0, -_height - 5), _spin, Vector2.ONE)
	var glass := Color(0.85, 0.92, 1.0)
	var level := vessel.total() / maxf(vessel.capacity(), 1.0)
	draw_rect(Rect2(-3, -4, 6, 7), Color(0.05, 0.05, 0.08))
	if level > 0.0:
		draw_rect(Rect2(-2, 2 - 5.0 * level, 4, 5.0 * level), vessel.mixed_color())
	draw_rect(Rect2(-3, -4, 6, 7), glass, false, 1.0)
	draw_rect(Rect2(-1, -6, 2, 2), glass)
	draw_rect(Rect2(-1, -3, 1, 2), Color(1, 1, 1, 0.7))
	draw_set_transform(Vector2.ZERO)
