class_name Status
## The statuses a creature can have. A creature keeps each one with the
## seconds it has left.

enum Kind {
	## Too hot (body above 60 °C). Takes damage every second.
	BURNING,
	## Too cold (body below −5 °C). Moves at a third of normal speed.
	FROZEN,
	## Can't move. Wears off with time, or when the creature is hurt.
	ASLEEP,
	## Standing in strong charge (above 50). Stunned for a moment and hurt once.
	SHOCKED,
}


## The status as readable text, such as "Burning".
static func name_of(kind: Kind) -> String:
	return Kind.keys()[kind].capitalize()


## A color for showing the status on screen.
static func color_of(kind: Kind) -> Color:
	match kind:
		Kind.BURNING:
			return Color(1.0, 0.45, 0.1)
		Kind.FROZEN:
			return Color(0.55, 0.85, 1.0)
		Kind.ASLEEP:
			return Color(0.75, 0.6, 1.0)
		Kind.SHOCKED:
			return Color(1.0, 0.95, 0.3)
	return Color.WHITE
