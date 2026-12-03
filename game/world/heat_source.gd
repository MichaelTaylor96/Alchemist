class_name HeatSource
extends StaticBody2D
## A fixed prop that holds the grid cell it stands on at one temperature, like
## a brazier or a block of ice. Heat spreads out from that cell as usual.

## The temperature it holds its cell at, in °C.
@export var temperature: float = 300.0

@onready var grid: WorldGrid = get_tree().get_first_node_in_group("world_grid")


func _ready() -> void:
	# Deferred so the grid has finished setting itself up first.
	grid.hold.call_deferred(global_position, temperature)


func _exit_tree() -> void:
	if grid:
		grid.release(global_position)
