class_name ChangePropertyEffect
extends Effect
## Raises one of the mixture's dials, or lowers it if the amount is negative.
## See Chamber.change for how each dial takes it.
##
## Temperature is special: the heat goes into a creature's body if the host is
## a creature, and into the ground if nothing is left in the chamber. Charge
## also goes into the ground under a spill or cloud, so it can run along a
## wire.

@export var property: Property.Kind = Property.Kind.TEMPERATURE
## Per mL used. Heat for temperature (see Heat), pH steps for 1 mL of
## mixture, charge, or mana.
@export var per_ml: float = 40.0


func apply(context: RuleContext, _ingredient: Ingredient, volume: float) -> void:
	var amount := per_ml * volume
	match property:
		Property.Kind.TEMPERATURE:
			if context.host is Creature:
				context.host.add_body_heat(amount)
			elif context.chamber.is_empty():
				context.grid.add_heat(context.position, amount)
			else:
				context.chamber.add_heat(amount)
		Property.Kind.CHARGE:
			context.chamber.change(property, amount)
			if context.host is Node2D and context.host.has_method("radius"):
				context.grid.add_charge(context.position, amount)
		_:
			context.chamber.change(property, amount)


func describe(volume: float) -> String:
	var amount := per_ml * volume
	match property:
		Property.Kind.TEMPERATURE:
			return "%+d heat" % roundi(amount)
		Property.Kind.PH:
			return "%+.1f pH·mL" % amount
		_:
			return "%+.1f %s" % [amount, Property.name_of(property)]
