@abstract
class_name Trigger
extends Resource
## When a rule fires. Each kind of trigger is a script that extends this one.
##
## There are two kinds. Event triggers fire once, at the moment something
## happens (a flask shattering). Condition triggers fire every tick while
## something is true (hotter than 50 °C).


## True for event triggers, false for condition triggers.
func is_event() -> bool:
	return false


## Whether the rule fires this tick.
@abstract func fires(context: RuleContext) -> bool


## A few words for the event log, such as "heated above 50 °C".
@abstract func describe() -> String
