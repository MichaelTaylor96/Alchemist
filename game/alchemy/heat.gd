class_name Heat
## Shared numbers and helpers for temperature. Temperatures are in °C.
##
## Heat is a game unit, not real joules. Adding heat to something raises its
## temperature by heat ÷ heat capacity, where a chamber's heat capacity is
## each ingredient's volume times that ingredient's heat_capacity.

## Room temperature. Everything drifts back toward it.
const AMBIENT := 20.0


## Formats a temperature like "23 °C".
static func format(celsius: float) -> String:
	return "%d °C" % roundi(celsius)
