class_name ElectrifiedTrigger
extends Trigger
## Fires every tick while the ground under the ingredient holds more than a
## set charge.

## Charge, from 0 to 100.
@export var above: float = 30.0


func fires(context: RuleContext) -> bool:
	return context.grid.charge_at(context.position) > above


func describe() -> String:
	return "electrified above %d" % roundi(above)
