class_name Reactions
extends Node
## Runs the level's chemistry in fixed ticks, ten times a second. Each level
## has one.
##
## Each tick, every host (a node in the "hosts" group) trades heat with the
## grid cell it's in, then heat spreads across the grid. Step 5b adds the
## ingredient rules to the tick.
##
## A host must have:
## - host_chambers() -> Array[Chamber]: what it holds
## - host_position() -> Vector2: where it is in the level
## - heat_coupling: float: how quickly it takes on its cell's temperature
##
## The tick stops while the game is paused, for example at the mixing bench.

## Seconds between ticks.
const TICK := 0.1
## Most ticks to run in one frame, so a long stall doesn't freeze the game
## while it catches up.
const MAX_TICKS_PER_FRAME := 3

@export var grid: WorldGrid

var _time := 0.0


func _process(delta: float) -> void:
	_time = minf(_time + delta, TICK * MAX_TICKS_PER_FRAME)
	while _time >= TICK:
		_time -= TICK
		tick()


func tick() -> void:
	for host in get_tree().get_nodes_in_group("hosts"):
		var at: Vector2 = host.host_position()
		for chamber: Chamber in host.host_chambers():
			grid.exchange(chamber, at, host.heat_coupling)
	grid.step()
