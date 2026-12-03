class_name Interactable
extends Node2D
## Something the player can use with E when standing close. The player picks
## the nearest one in the "interactables" group, and the HUD shows prompt().

## How close the player must be, in pixels.
var reach := 22.0


func _enter_tree() -> void:
	add_to_group("interactables")


func prompt() -> String:
	return "Use"


func can_interact(_player: Player) -> bool:
	return true


func interact(_player: Player) -> void:
	pass


## Where the prompt and reach are measured from.
func focus_point() -> Vector2:
	return global_position + Vector2(0, -6)
