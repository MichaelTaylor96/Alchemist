class_name IngestedTrigger
extends Trigger
## Fires when a creature drinks the ingredient or breathes it in from a gas
## cloud. While someone keeps drinking, it fires every tick, so a rule with
## uses_share 1.0 acts on everything as it goes down.


func is_event() -> bool:
	return true


func fires(context: RuleContext) -> bool:
	return context.events.has(&"ingested")


func describe() -> String:
	return "ingested"
