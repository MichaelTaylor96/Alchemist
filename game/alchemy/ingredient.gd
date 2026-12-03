class_name Ingredient
extends Resource
## An alchemically prepared substance that can go into a potion.
## Each ingredient is a .tres file in data/ingredients/, edited in the Inspector.
## Triggers and effects will be added here in step 5.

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


## The form as readable text, such as "liquid".
func form_name() -> String:
	return Form.keys()[form].to_lower()
