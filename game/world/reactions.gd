class_name Reactions
extends Node
## Runs the level's chemistry in fixed ticks, ten times a second. Each level
## has one, found through the "reactions" group.
##
## Each tick:
## 1. Every host trades heat with the grid cell it's in, and with any other
##    host it's touching (a gas cloud over a puddle). Then heat spreads across
##    the grid, and charge runs through conductive spills and fades, in the
##    ground and in every mixture.
## 2. Every rule of every ingredient in every host is checked. Rules that fire
##    use up some of their ingredient (and mana, if they cost it) and apply
##    their effect, scaled by the ingredient's share of the mixture.
## 3. The events that happened since the last tick (such as a flask
##    shattering) are cleared. Anything an effect causes, including new
##    events, is seen next tick. That's what makes chain reactions.
##
## A host is a node in the "hosts" group, and must have:
## - host_chambers() -> Array[Chamber]: what it holds
## - host_position() -> Vector2: where it is in the level
## - heat_coupling: float: how quickly it takes on its cell's temperature
## It can also have shatter_chamber(chamber), called when something explodes
## inside it, react_tick(grid, tick), called every tick before the rules
## (creatures use it for body heat, breathing and statuses), and
## after_rules(tick), called after them (creatures digest then).
##
## The tick stops while the game is paused, for example at the mixing bench.

## Seconds between ticks.
const TICK := 0.1
## Most ticks to run in one frame, so a long stall doesn't freeze the game
## while it catches up.
const MAX_TICKS_PER_FRAME := 3
## How strongly touching hosts trade heat with each other each tick.
const CONTACT_COUPLING := 0.2
## Reactions that keep firing are added up and logged this often, in seconds,
## so a fire doesn't post ten lines a second.
const LOG_INTERVAL := 0.5
## A reaction that has used less than this many mL waits to be logged until
## it has used more, or until LOG_MAX_WAIT has passed. Keeps slow, steady
## changes, like ice melting in a flask, from flooding the log.
const LOG_MIN_VOLUME := 0.5
const LOG_MAX_WAIT := 5.0

@export var grid: WorldGrid

var _time := 0.0
## Events waiting for the next tick: host -> [event names].
var _pending: Dictionary[Node, Array] = {}
## Events being handled this tick.
var _events: Dictionary[Node, Array] = {}
## False from the start of a tick until its rules have run. Events reported
## in that window (such as breathing in gas) are handled in the same tick.
var _rules_done := true
## Volume used by each rule since the last log line: [ingredient, rule] ->
## (mL used, mL after scaling by concentration).
var _log_totals: Dictionary[Array, Vector2] = {}
var _since_log := 0.0
var _since_full_log := 0.0


func _enter_tree() -> void:
	add_to_group("reactions")


func _process(delta: float) -> void:
	_time = minf(_time + delta, TICK * MAX_TICKS_PER_FRAME)
	while _time >= TICK:
		_time -= TICK
		tick()


## Tells Reactions something happened to a host, such as &"aggravated". Event
## triggers see it on the next tick.
func notify(host: Node, event: StringName) -> void:
	var queue := _pending if _rules_done else _events
	if not queue.has(host):
		queue[host] = []
	if not queue[host].has(event):
		queue[host].append(event)


func tick() -> void:
	_events = _pending
	_pending = {}
	_rules_done = false
	var hosts := get_tree().get_nodes_in_group("hosts")
	for host in hosts:
		var at: Vector2 = host.host_position()
		for chamber: Chamber in host.host_chambers():
			grid.exchange(chamber, at, host.heat_coupling)
	_exchange_touching(hosts)
	grid.step()
	_mark_conductive(hosts)
	grid.step_charge()
	_update_charge(hosts)
	for host in hosts:
		if host.has_method("react_tick"):
			host.react_tick(grid, TICK)
	for host in hosts:
		if is_instance_valid(host) and not host.is_queued_for_deletion():
			_run_rules(host)
	_rules_done = true
	for host in hosts:
		if is_instance_valid(host) and host.has_method("after_rules"):
			host.after_rules(TICK)
	_events.clear()
	_since_log += TICK
	_since_full_log += TICK
	if _since_log >= LOG_INTERVAL:
		_flush_log(_since_full_log >= LOG_MAX_WAIT)


## Charge in every mixture fades at the same rate as on the ground. Spills and
## clouds also pick up the charge of the ground they're on, so a charged wire
## electrifies whatever lies along it.
func _update_charge(hosts: Array[Node]) -> void:
	for host in hosts:
		var on_ground: bool = host is Node2D and host.has_method("radius")
		for chamber: Chamber in host.host_chambers():
			chamber.charge *= WorldGrid.CHARGE_KEPT
			if chamber.charge < 0.1:
				chamber.charge = 0.0
			if on_ground and not chamber.is_empty():
				chamber.charge = maxf(chamber.charge, grid.charge_at(host.host_position()))


## Marks the cells under spills that hold a conductive ingredient, and the
## cells of anything in the "conductors" group (such as a copper plate).
func _mark_conductive(hosts: Array[Node]) -> void:
	grid.clear_conductive()
	for conductor: Node2D in get_tree().get_nodes_in_group("conductors"):
		grid.mark_conductive(conductor.global_position, 0.0)
	for host in hosts:
		if host is Spill:
			for ingredient: Ingredient in host.chamber.contents:
				if ingredient.conductive:
					grid.mark_conductive(host.global_position, host.radius())
					break


## Hosts in the world that overlap trade heat directly, so a cloud over a
## fire heats up even if the ground under it doesn't get that hot.
func _exchange_touching(hosts: Array[Node]) -> void:
	var placed: Array[Node2D] = []
	for host in hosts:
		if host is Node2D and host.has_method("radius"):
			placed.append(host)
	for i in placed.size():
		for j in range(i + 1, placed.size()):
			var a := placed[i]
			var b := placed[j]
			if a.global_position.distance_to(b.global_position) <= a.radius() + b.radius():
				Heat.exchange(a.chamber, b.chamber, CONTACT_COUPLING)


func _run_rules(host: Node) -> void:
	var events: Array[StringName] = []
	events.assign(_events.get(host, []))
	for chamber: Chamber in host.host_chambers():
		var context := RuleContext.new()
		context.host = host
		context.chamber = chamber
		context.position = host.host_position()
		context.events = events
		context.reactions = self
		context.grid = grid
		for ingredient: Ingredient in chamber.contents.keys():
			for rule in ingredient.rules:
				if rule.trigger == null or rule.effect == null:
					continue
				var available := chamber.volume_of(ingredient)
				if available <= 0.0:
					break
				if not rule.trigger.fires(context):
					continue
				var wanted := rule.volume_to_use(available, TICK)
				if rule.mana_per_ml > 0.0:
					wanted = minf(wanted, chamber.mana_total() / rule.mana_per_ml)
				# Measured before anything is used up.
				var strength := chamber.concentration(ingredient)
				var used := chamber.remove(ingredient, wanted)
				if used <= 0.0:
					continue
				chamber.spend_mana(minf(used * rule.mana_per_ml, chamber.mana_total()))
				# Logged before the effect, so an explosion's own line comes first.
				var key := [ingredient, rule]
				_log_totals[key] = _log_totals.get(key, Vector2.ZERO) + Vector2(used, used * strength)
				rule.effect.apply(context, ingredient, used * strength)
				if not is_instance_valid(host) or host.is_queued_for_deletion():
					return


## How hard an explosion pushes a creature at its center, in pixels per second.
const BLAST_PUSH := 260.0


## A blast at `at`. Spreads `heat` over the cells it covers, hurts creatures
## in reach (`damage` at the center, half at the edge) and pushes them away,
## aggravates every spill and cloud it reaches, and shatters flasks in the air.
## If it went off inside a host that can break (a carried flask), that breaks too.
func explode(at: Vector2, radius: float, heat: float, damage: float = 0.0, source: Node = null, chamber: Chamber = null) -> void:
	if source and chamber and source.has_method("shatter_chamber"):
		source.shatter_chamber(chamber)

	var cells: Array[Vector2] = []
	var reach := ceili(radius / grid.cell_size)
	var center := grid.cell_of(at)
	for y in range(-reach, reach + 1):
		for x in range(-reach, reach + 1):
			var cell := center + Vector2i(x, y)
			var middle := (Vector2(cell) + Vector2(0.5, 0.5)) * grid.cell_size
			if middle.distance_to(at) <= radius + grid.cell_size * 0.5 and grid.is_open(cell):
				cells.append(middle)
	for middle in cells:
		grid.add_heat(middle, heat / cells.size())

	for host in get_tree().get_nodes_in_group("hosts"):
		if host is Node2D:
			var host_radius: float = host.radius() if host.has_method("radius") else 0.0
			if host.global_position.distance_to(at) <= radius + host_radius:
				notify(host, &"aggravated")
	for creature: Creature in get_tree().get_nodes_in_group("creatures"):
		var offset := creature.host_position() - at
		var distance := offset.length()
		if distance <= radius:
			var closeness := 1.0 - distance / radius
			creature.hurt(damage * (0.5 + 0.5 * closeness))
			var away := offset.normalized() if distance > 0.5 else Vector2.DOWN
			creature.push(away * BLAST_PUSH * (0.5 + 0.5 * closeness))
	for flying in get_tree().get_nodes_in_group("thrown_vessels"):
		if flying.global_position.distance_to(at) <= radius:
			flying.shatter()

	var flash := Explosion.new()
	flash.radius = radius
	flash.position = at
	var spills: Node = get_tree().get_first_node_in_group("spills")
	(spills.get_parent() if spills else get_parent()).add_child(flash)
	_flush_log(true)


## Writes the added-up reactions to the event log. Small ones wait unless
## `everything` is true.
func _flush_log(everything := false) -> void:
	_since_log = 0.0
	if everything:
		_since_full_log = 0.0
	for key in _log_totals.keys():
		var used: float = _log_totals[key].x
		var effective: float = _log_totals[key].y
		if used < LOG_MIN_VOLUME and not everything:
			continue
		var ingredient: Ingredient = key[0]
		var rule: Rule = key[1]
		EventLog.add("%s (%s): %s, %s used" % [ingredient.display_name, rule.trigger.describe(),
				rule.effect.describe(effective), Volume.format(used)])
		_log_totals.erase(key)
