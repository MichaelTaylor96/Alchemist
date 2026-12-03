class_name AggravatedTrigger
extends Trigger
## Fires once when the ingredient is shaken up violently: its vessel shatters,
## or an explosion reaches it.


func is_event() -> bool:
	return true


func fires(context: RuleContext) -> bool:
	return context.events.has(&"aggravated")


func describe() -> String:
	return "aggravated"
