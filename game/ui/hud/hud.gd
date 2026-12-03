extends CanvasLayer
## The in-game HUD: the vessel hotbar, and the player's health, body
## temperature and statuses in the top-right corner.

## The player's VesselHands, set in the room scene.
@export var hands: VesselHands
## The player's Creature, set in the room scene.
@export var creature: Creature

@onready var status_label: Label = $StatusLabel


func _ready() -> void:
	$VesselHotbar.bind(hands)
	creature.changed.connect(_refresh_status)
	_refresh_status()


func _refresh_status() -> void:
	var parts: PackedStringArray = ["Health %d" % ceili(creature.health), "Body %s" % Heat.format(creature.body_temperature)]
	for kind in creature.statuses:
		parts.append("%s %.0fs" % [Status.name_of(kind), ceilf(creature.statuses[kind])])
	status_label.text = "   ".join(parts)
