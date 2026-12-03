class_name Rule
extends Resource
## One thing an ingredient does: when its trigger fires, its effect happens,
## and some of the ingredient is used up. An ingredient has a list of these.
##
## The effect's strength is multiplied by the mL used, so a bigger dose has a
## bigger effect, and a reaction stops when its ingredient runs out. It is
## also multiplied by the ingredient's share of the mixture, so a diluted
## ingredient has a weaker effect.

## When the rule fires. Pick a type, such as PropertyTrigger, in the Inspector.
@export var trigger: Trigger
## What happens when it fires. Pick a type, such as ChangePropertyEffect.
@export var effect: Effect
## For condition triggers (such as PropertyTrigger): mL used per second while firing.
@export var uses_per_second: float = 4.0
## The share of what's there used each time it fires, from 0 to 1. Event
## triggers (aggravated) always use this. A condition trigger uses it instead
## of uses_per_second when it's above 0, for example 1.0 for an explosion that
## uses everything at once.
@export_range(0.0, 1.0) var uses_share: float = 0.0
## Mana the mixture must spend per mL used. If there isn't enough mana, the
## rule uses only as much as the mana pays for, or doesn't fire at all.
@export var mana_per_ml: float = 0.0


## How many mL to use this tick, given how much is there.
func volume_to_use(available: float, tick: float) -> float:
	if trigger.is_event() or uses_share > 0.0:
		return available * uses_share
	return minf(uses_per_second * tick, available)
