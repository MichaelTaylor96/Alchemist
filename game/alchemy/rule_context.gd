class_name RuleContext
extends RefCounted
## Everything a trigger or effect needs to know about where an ingredient is
## right now. Reactions makes one for each chamber it checks.

## The host: a spill, gas cloud, the player's inventory, and so on.
var host: Node
## The chamber holding the ingredient.
var chamber: Chamber
## Where the host is in the level.
var position: Vector2
## Events that happened to the host since the last tick, such as &"aggravated".
var events: Array[StringName] = []
var reactions: Reactions
var grid: WorldGrid
