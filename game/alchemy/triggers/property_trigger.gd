class_name PropertyTrigger
extends Trigger
## Fires every tick while one of the mixture's dials is above (or below) a
## value. See Property for the dials. For example: temperature above 50 °C,
## pH below 4, charge above 30, mana above 2.

enum Compare { ABOVE, BELOW }

@export var property: Property.Kind = Property.Kind.TEMPERATURE
@export var compare: Compare = Compare.ABOVE
## In the property's own unit: °C, pH, charge, mana per mL or g/mL.
@export var value: float = 50.0


func fires(context: RuleContext) -> bool:
	var now := context.chamber.level(property)
	return now > value if compare == Compare.ABOVE else now < value


func describe() -> String:
	var amount := "%.1f" % value if property == Property.Kind.PH else Property.format(property, value)
	return "%s %s %s" % [Property.name_of(property), "above" if compare == Compare.ABOVE else "below", amount]
