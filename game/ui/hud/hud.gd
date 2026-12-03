extends CanvasLayer
## The in-game HUD. For now it only holds the vessel hotbar.

## The player's VesselHands, set in the room scene.
@export var hands: VesselHands


func _ready() -> void:
	$VesselHotbar.bind(hands)
