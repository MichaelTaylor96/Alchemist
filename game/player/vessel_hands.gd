class_name VesselHands
extends Node2D
## How the player uses vessels in the world:
## - 1-3 select a vessel
## - hold Q to drink from it (it goes into the player's Creature stomach)
## - hold right-click to pour it on the ground in front of you
## - left-click to throw it at the mouse, where it shatters
## It also draws the aiming marker and the pouring stream.

## Emitted when a different vessel is selected.
signal selection_changed(index: int)

@export var inventory: Inventory
## How fast you drink while Q is held, in mL per second.
@export var drink_rate: float = Volume.POUR_RATE
## How fast you pour while right-click is held, in mL per second.
@export var pour_rate: float = Volume.POUR_RATE
## Farthest you can throw, in pixels (8 tiles).
@export var throw_range: float = 128.0
## How far in front of you a pour lands, in pixels.
@export var pour_reach: float = 14.0

var selected_index := 0
## What's been swallowed or poured so far in the current action. Each is
## logged as one event when you let go, instead of once per frame.
var _sip: Dictionary[Ingredient, float] = {}
var _poured: Dictionary[Ingredient, float] = {}
var _gulp := 0.0

@onready var player: Player = get_parent()
@onready var creature: Creature = player.get_node("Creature")
## Where poured and splashed ingredients go: the level's Spills node.
@onready var spills: Spills = get_tree().get_first_node_in_group("spills")


func _ready() -> void:
	# Vessels can disappear without a throw, for example by exploding.
	inventory.changed.connect(_keep_selection_in_range)


func _keep_selection_in_range() -> void:
	var in_range := clampi(selected_index, 0, maxi(inventory.vessels.size() - 1, 0))
	if in_range != selected_index:
		selected_index = in_range
		selection_changed.emit(selected_index)


func selected() -> Vessel:
	return inventory.vessels[selected_index] if selected_index < inventory.vessels.size() else null


func _unhandled_input(event: InputEvent) -> void:
	for i in 5:
		if event.is_action_pressed("select_vessel_%d" % (i + 1)) and i < inventory.vessels.size():
			_finish_actions()
			selected_index = i
			selection_changed.emit(i)
	if event.is_action_pressed("throw") and creature.can_move and not player.is_dead():
		_throw()
	if event is InputEventMouseButton and event.pressed and inventory.vessels.size() > 1:
		var step := 0
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			step = 1
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			step = -1
		if step != 0:
			_finish_actions()
			selected_index = posmod(selected_index + step, inventory.vessels.size())
			selection_changed.emit(selected_index)
			Sfx.ui(&"tick", -10.0)


func _process(delta: float) -> void:
	var vessel := selected()
	var has_liquid := vessel != null and not vessel.is_empty()

	if not creature.can_move:
		has_liquid = false  # Asleep: no drinking or pouring.

	if Input.is_action_pressed("drink") and has_liquid:
		var levels := vessel.levels()
		var sip := vessel.take(drink_rate * delta)
		creature.ingest(sip, levels)
		_add_to(_sip, sip)
		_gulp -= delta
		if _gulp <= 0.0:
			_gulp = 0.35
			Sfx.play(&"gulp", global_position, -6.0)
	elif Input.is_action_pressed("pour") and has_liquid:
		var levels := vessel.levels()
		var taken := vessel.take(pour_rate * delta)
		spills.add(_pour_point(), taken, 1.0, levels)
		_add_to(_poured, taken)
		if randf() < 0.5:
			Fx.burst(&"pour", _pour_point(), vessel.mixed_color())
	else:
		_finish_actions()
	queue_redraw()


## Where a pour lands: a little in front of the player.
func _pour_point() -> Vector2:
	return global_position + player.facing_vector() * pour_reach


## Where a throw would land: at the mouse, but no farther than throw_range.
func _aim_point() -> Vector2:
	return global_position + (get_global_mouse_position() - global_position).limit_length(throw_range)


func _throw() -> void:
	var vessel := selected()
	if vessel == null:
		return
	_finish_actions()
	inventory.remove_vessel(vessel)
	var flying := ThrownVessel.new()
	spills.add_sibling(flying)
	flying.launch(vessel, global_position + Vector2(0, -6), _aim_point(), spills, player)
	player.look_at_point(_aim_point())
	Game.stats.thrown += 1
	Sfx.play(&"throw", global_position, -4.0)
	selected_index = clampi(selected_index, 0, maxi(inventory.vessels.size() - 1, 0))
	selection_changed.emit(selected_index)


func _add_to(total: Dictionary[Ingredient, float], amounts: Dictionary[Ingredient, float]) -> void:
	for ingredient in amounts:
		total[ingredient] = total.get(ingredient, 0.0) + amounts[ingredient]


## Logs a sip or pour that just ended, if there was one.
func _finish_actions() -> void:
	_log("Drank", _sip)
	_log("Poured", _poured)


func _log(verb: String, amounts: Dictionary[Ingredient, float]) -> void:
	if amounts.is_empty():
		return
	var sum := 0.0
	for volume in amounts.values():
		sum += volume
	EventLog.add("%s %s: %s" % [verb, Volume.format(sum), EventLog.describe(amounts)])
	amounts.clear()


func _draw() -> void:
	# Aiming: a dotted arc showing where a throw would land, tinted with
	# what's in the flask.
	var vessel := selected()
	if vessel != null and not player.is_dead():
		var aim := to_local(_aim_point())
		var start := Vector2(0, -6)
		var dist := start.distance_to(aim)
		var peak := 8.0 + dist * 0.3
		var tint := vessel.mixed_color() if not vessel.is_empty() else Color(0.8, 0.9, 1.0)
		var t0 := fmod(Time.get_ticks_msec() * 0.0015, 1.0)
		for i in 12:
			var t := (i + t0) / 12.0
			var p := start.lerp(aim, t) + Vector2(0, -4.0 * peak * t * (1.0 - t))
			draw_rect(Rect2(p.round(), Vector2.ONE), Color(tint.lightened(0.3), 0.25 + 0.5 * t))
		var pulse := 4.0 + sin(Time.get_ticks_msec() * 0.008) * 0.8
		draw_set_transform(aim, 0.0, Vector2(1.0, 0.55))
		draw_arc(Vector2.ZERO, pulse, 0.0, TAU, 20, Color(tint.lightened(0.4), 0.8), 1.0)
		draw_arc(Vector2.ZERO, pulse + 3.0, 0.0, TAU, 20, Color(tint, 0.25), 1.0)
		draw_set_transform(Vector2.ZERO)
	# Stream while pouring.
	if not _poured.is_empty() and Input.is_action_pressed("pour") and vessel:
		var c := vessel.mixed_color()
		var from := Vector2(player.facing_vector().x * 4.0, -8)
		var to := to_local(_pour_point())
		var mid := from.lerp(to, 0.5) + Vector2(0, -3)
		draw_polyline(PackedVector2Array([from, mid, to]), c.darkened(0.3), 3.0)
		draw_polyline(PackedVector2Array([from, mid, to]), c, 1.0)
