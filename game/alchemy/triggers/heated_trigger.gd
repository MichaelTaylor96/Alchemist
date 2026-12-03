class_name HeatedTrigger
extends Trigger
## Fires every tick while the ingredient is hotter than a temperature.

## In °C.
@export var above: float = 50.0


func fires(context: RuleContext) -> bool:
	return context.chamber.temperature > above


func describe() -> String:
	return "heated above %s" % Heat.format(above)
