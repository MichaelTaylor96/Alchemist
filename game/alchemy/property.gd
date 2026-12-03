class_name Property
## The physical dials every mixture has. Triggers read these, and the Change
## Property effect changes them. A mixture is whatever is in one chamber,
## spill or cloud: everything in it shares the same dials.
##
## - TEMPERATURE: °C. Spreads to neighbours and drifts toward the room.
## - PH: 0 to 14, 7 is neutral. Acids and bases even out when mixed.
## - CHARGE: 0 to 100. Fades every tick; spills and clouds pick it up from
##   the ground under them.
## - MANA: per mL. Never changes on its own. Only rules make it or use it up.
## - DENSITY: g/mL. Worked out from the ingredients in the mix, so it can't be
##   changed directly.

enum Kind { TEMPERATURE, PH, CHARGE, MANA, DENSITY }

const NEUTRAL_PH := 7.0


## The property's name, such as "pH".
static func name_of(kind: Kind) -> String:
	return ["temperature", "pH", "charge", "mana", "density"][kind]


## A value written with its unit, such as "23 °C" or "pH 4.5".
static func format(kind: Kind, value: float) -> String:
	match kind:
		Kind.TEMPERATURE:
			return Heat.format(value)
		Kind.PH:
			return "pH %.1f" % value
		Kind.CHARGE:
			return "%d charge" % roundi(value)
		Kind.MANA:
			return "%.1f mana/mL" % value
		_:
			return "%.2f g/mL" % value
