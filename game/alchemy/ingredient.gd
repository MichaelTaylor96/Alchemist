class_name Ingredient
extends Resource
## An alchemically prepared substance that can go into a potion.
## Each ingredient is a .tres file in data/ingredients/, edited in the Inspector.
## What it does: each rule is a trigger plus an effect. See Rule.

## The three physical forms an ingredient can take.
enum Form { LIQUID, GAS, POWDER }

## The name shown in menus.
@export var display_name: String = ""
## Flavor text, and notes on how it should behave.
@export_multiline var description: String = ""
@export var form: Form = Form.LIQUID
## Used for the liquid in a flask, puddles, clouds and so on.
@export var color: Color = Color.WHITE
## Optional picture for menus. Leave empty for now.
@export var icon: Texture2D
## How much heat it takes to warm 1 mL of this by 1 °C. Higher numbers
## heat up and cool down more slowly. See Heat.
@export var heat_capacity: float = 1.0
## pH a fresh batch starts at: below 7 is acidic, above 7 is basic.
@export_range(0.0, 14.0, 0.1) var ph: float = Property.NEUTRAL_PH
## Mana per mL a fresh batch carries. Rules with a mana cost use it up.
@export var mana: float = 0.0
## In g/mL. Water is 1. Nothing uses it yet beyond triggers; later it will
## decide what floats, sinks and rises.
@export var density: float = 1.0
## Lets electric charge pass through spills of it, like a wire.
@export var conductive: bool = false
## What this ingredient does, and when. Checked ten times a second by Reactions.
@export var rules: Array[Rule] = []


## The form as readable text, such as "liquid".
func form_name() -> String:
	return Form.keys()[form].to_lower()
