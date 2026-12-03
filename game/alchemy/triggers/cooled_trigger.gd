class_name CooledTrigger
extends Trigger
## Fires every tick while the ingredient is colder than a temperature.

## In °C.
@export var below: float = 0.0


func fires(context: RuleContext) -> bool:
	return context.chamber.temperature < below


func describe() -> String:
	return "cooled below %s" % Heat.format(below)
