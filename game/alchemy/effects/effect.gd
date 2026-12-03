@abstract
class_name Effect
extends Resource
## What happens when a rule fires. Each kind of effect is a script that
## extends this one. Effects are given the mL that was used up, and scale
## with it.


## Makes the effect happen. `volume` is how many mL of `ingredient` were used.
@abstract func apply(context: RuleContext, ingredient: Ingredient, volume: float) -> void


## A few words for the event log, such as "+120 heat".
@abstract func describe(volume: float) -> String
