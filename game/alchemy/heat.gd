class_name Heat
## Shared numbers and helpers for temperature. Temperatures are in °C.
##
## Heat is a game unit, not real joules. Adding heat to something raises its
## temperature by heat ÷ heat capacity, where a chamber's heat capacity is
## each ingredient's volume times that ingredient's heat_capacity.

## Room temperature. Everything drifts back toward it.
const AMBIENT := 20.0


## Trades heat directly between two chambers that are touching, such as a gas
## cloud hanging over a burning puddle. `coupling` is the share of the way
## both move toward an even temperature, from 0 to 1. No heat is created or
## lost.
static func exchange(a: Chamber, b: Chamber, coupling: float) -> void:
	var a_capacity := a.heat_capacity()
	var b_capacity := b.heat_capacity()
	if a_capacity <= 0.0 or b_capacity <= 0.0:
		return
	var even := (a.temperature * a_capacity + b.temperature * b_capacity) / (a_capacity + b_capacity)
	var change := (even - a.temperature) * coupling
	a.temperature += change
	b.temperature -= change * a_capacity / b_capacity


## Formats a temperature like "23 °C".
static func format(celsius: float) -> String:
	return "%d °C" % roundi(celsius)
