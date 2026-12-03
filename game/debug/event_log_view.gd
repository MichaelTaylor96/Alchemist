extends CanvasLayer
## Shows the last few EventLog entries in the bottom-left corner.

## How many entries to show at once.
@export var lines_shown: int = 4

@onready var label: Label = $Label


func _ready() -> void:
	EventLog.added.connect(func(_text): _refresh())
	_refresh()


func _refresh() -> void:
	var start := maxi(EventLog.entries.size() - lines_shown, 0)
	label.text = "\n".join(EventLog.entries.slice(start))
