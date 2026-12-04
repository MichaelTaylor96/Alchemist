class_name Creature
extends Node
## Gives its parent a body: health, a body temperature, a stomach and
## statuses. The player and the test dummies each have one.
##
## It's a host, so ingredients in the stomach react like ingredients anywhere
## else. Drinking (and breathing a gas cloud) puts ingredients in the stomach
## and raises the "ingested" event. Everything here runs on Reactions' tick
## through react_tick().

## Emitted when health, body temperature or statuses change.
signal changed
## Emitted for each bit of damage taken, with the amount.
signal damaged(amount: float)
## Emitted once when health reaches 0.
signal died
## Emitted when a sound reaches the creature, with where it came from.
signal heard(at: Vector2)

## A healthy body's temperature, in °C. The body drifts back toward it.
const NORMAL_TEMPERATURE := 37.0
## How much heat the body holds per °C. See Heat.
const BODY_HEAT_CAPACITY := 100.0
## Body above this is Burning, below FROZEN_BELOW is Frozen.
const BURNING_ABOVE := 60.0
const FROZEN_BELOW := -5.0
## Health lost per second while Burning.
const BURN_DAMAGE := 8.0
## Charge under a creature above this shocks it.
const SHOCK_ABOVE := 50.0
## Damage from being shocked, once each time it starts.
const SHOCK_DAMAGE := 10.0
## How long a shock stuns, in seconds.
const SHOCK_TIME := 0.6
## mL per second breathed in from a gas cloud you're standing in.
const BREATH_RATE := 5.0
## Roughly how wide the body is, in pixels. A gas cloud this close counts as
## touching it.
const BODY_RADIUS := 8.0
## mL per second the stomach gets rid of.
const DIGEST_RATE := 5.0

@export var max_health: float = 100.0
## How strongly the air around affects body temperature, from 0 to 1. At 0.25,
## standing in 100 °C air pulls the body toward 37 + 0.25 × 80 = 57 °C.
@export var heat_sensitivity: float = 0.25
## Share of the way the body moves toward that temperature each tick.
@export var temperature_drift: float = 0.05
## Fire creatures don't burn.
@export var burn_immune := false
## Health lost per second while Burning.
@export var burn_damage: float = BURN_DAMAGE
## Below this body temperature the creature takes cold_damage per second.
## Off (-INF) for most creatures; fire creatures use it.
@export var cold_below: float = -INF
@export var cold_damage: float = 0.0
## The temperature the body drifts back to, in °C.
@export var normal_temperature: float = NORMAL_TEMPERATURE

var health := 0.0
var body_temperature := NORMAL_TEMPERATURE
## What's been drunk or breathed in and not digested yet.
var stomach := Chamber.new()
## Status -> seconds left.
var statuses: Dictionary[Status.Kind, float] = {}
## For the death message, so it's logged once.
var _down := false

## Creatures that can move check this. The Player's speed uses it.
var can_move: bool:
	get:
		return not statuses.has(Status.Kind.ASLEEP) and not statuses.has(Status.Kind.SHOCKED)


func _enter_tree() -> void:
	add_to_group("hosts")
	add_to_group("creatures")


func _init() -> void:
	stomach.capacity = INF


func _ready() -> void:
	reset()


## Back to full health, normal temperature, an empty stomach and no statuses.
## Used at the start and by F2.
func reset() -> void:
	health = max_health
	body_temperature = normal_temperature
	stomach.clear()
	stomach.temperature = normal_temperature
	statuses.clear()
	_down = false
	changed.emit()


## The name used in the event log, such as "You" or "Dummy 2".
func display_name() -> String:
	return "You" if get_parent() is Player else String(get_parent().name)


## Puts ingredients in the stomach, with the dials (`levels`) they arrive at, and tells Reactions, so
## their Ingested rules fire on the next tick.
func ingest(amounts: Dictionary[Ingredient, float], levels: Levels = null) -> void:
	if amounts.is_empty():
		return
	for ingredient in amounts:
		stomach.add(ingredient, amounts[ingredient], levels)
	var reactions: Reactions = get_tree().get_first_node_in_group("reactions")
	if reactions:
		reactions.notify(self, &"ingested")


## Gives a status for `seconds`, or extends it if that's longer than what's left.
func add_status(kind: Status.Kind, seconds: float) -> void:
	var had := statuses.has(kind)
	statuses[kind] = maxf(statuses.get(kind, 0.0), seconds)
	if not had:
		EventLog.add("%s: %s" % [display_name(), Status.name_of(kind)])
	changed.emit()


## Adds `seconds` to a status, starting it if needed. Used for doses, so
## drinking a potion a sip at a time adds up to the same as drinking it at once.
func extend_status(kind: Status.Kind, seconds: float) -> void:
	add_status(kind, statuses.get(kind, 0.0) + seconds)


func hurt(damage: float) -> void:
	if damage <= 0.0:
		return
	if _down:
		return
	health = maxf(health - damage, 0.0)
	statuses.erase(Status.Kind.ASLEEP)  # Pain wakes you up.
	damaged.emit(damage)
	if health <= 0.0 and not _down:
		_down = true
		EventLog.add("You would have died. (F2 resets)" if get_parent() is Player else "%s is destroyed." % display_name())
		died.emit()
	changed.emit()


## True once health has reached 0.
func is_down() -> bool:
	return _down


## Restores health, up to max_health.
func heal(amount: float) -> void:
	if amount <= 0.0 or _down:
		return
	health = minf(health + amount, max_health)
	changed.emit()


## A sound reached the creature. For now any sound wakes it up. Later,
## enemies will come to look.
func hear(at: Vector2, _loudness: float) -> void:
	heard.emit(at)
	if statuses.has(Status.Kind.ASLEEP):
		statuses.erase(Status.Kind.ASLEEP)
		EventLog.add("%s woke up" % display_name())
		changed.emit()


## Pushes the creature, if it can be moved. `impulse` is in pixels per second.
func push(impulse: Vector2) -> void:
	var body := get_parent()
	if body is CharacterBody2D:
		body.velocity += impulse


## Adds heat straight to the body, such as from a hot stomach.
func add_body_heat(heat: float) -> void:
	body_temperature += heat / BODY_HEAT_CAPACITY


## Called by Reactions every tick, before the rules are checked.
func react_tick(grid: WorldGrid, tick: float) -> void:
	var at := host_position()
	_breathe(tick)

	# The stomach and the body share heat.
	if not stomach.is_empty():
		var stomach_capacity := stomach.heat_capacity()
		var even := (stomach.temperature * stomach_capacity + body_temperature * BODY_HEAT_CAPACITY) \
				/ (stomach_capacity + BODY_HEAT_CAPACITY)
		var change := (even - stomach.temperature) * 0.3
		stomach.temperature += change
		body_temperature -= change * stomach_capacity / BODY_HEAT_CAPACITY

	# The body drifts toward a temperature set by the air around it. The
	# ground isn't changed by this, so creatures don't leave warm footprints
	# on the overlay.
	var air := grid.temperature_at(at)
	var target := normal_temperature + (air - Heat.AMBIENT) * heat_sensitivity
	body_temperature += (target - body_temperature) * temperature_drift

	_update_statuses(tick)
	if grid.charge_at(at) > SHOCK_ABOVE and not statuses.has(Status.Kind.SHOCKED):
		add_status(Status.Kind.SHOCKED, SHOCK_TIME)
		hurt(SHOCK_DAMAGE)
	changed.emit()


## Called by Reactions every tick, after the rules, so what was just drunk
## gets to react before any of it is digested.
func after_rules(tick: float) -> void:
	stomach.take(DIGEST_RATE * tick)


func _breathe(tick: float) -> void:
	var at := host_position()
	for host in get_tree().get_nodes_in_group("hosts"):
		if host is GasCloud and not host.is_queued_for_deletion() \
				and host.global_position.distance_to(at) <= host.radius() + BODY_RADIUS:
			var levels: Levels = host.chamber.levels()
			ingest(host.chamber.take(BREATH_RATE * tick), levels)


func _update_statuses(tick: float) -> void:
	if body_temperature > BURNING_ABOVE and not burn_immune:
		add_status(Status.Kind.BURNING, 1.0)
	if body_temperature < FROZEN_BELOW:
		add_status(Status.Kind.FROZEN, 1.0)
	for kind in statuses.keys():
		statuses[kind] -= tick
		if statuses[kind] <= 0.0:
			statuses.erase(kind)
	if statuses.has(Status.Kind.BURNING):
		hurt(burn_damage * tick)
	if body_temperature < cold_below:
		hurt(cold_damage * tick)


# --- Host -------------------------------------------------------------------

## The stomach doesn't trade heat with the ground; it trades with the body
## in react_tick() instead.
var heat_coupling := 0.0


func host_chambers() -> Array[Chamber]:
	return [stomach]


func host_position() -> Vector2:
	return get_parent().global_position
