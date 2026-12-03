class_name ChargeEffect
extends Effect
## Adds electric charge to the ground where the host is. If that ground is
## part of a conductive patch (a Brine spill), the charge runs through all of it.

## Charge per mL used. A cell holds at most 100.
@export var charge_per_ml: float = 2.0


func apply(context: RuleContext, _ingredient: Ingredient, volume: float) -> void:
	context.grid.add_charge(context.position, charge_per_ml * volume)


func describe(volume: float) -> String:
	return "+%d charge" % roundi(charge_per_ml * volume)
