class_name AlchemyBench
extends Interactable
## A workbench where you can brew: opens the mixing bench screen.


func _ready() -> void:
	var s := Sprite2D.new()
	s.texture = load("res://assets/art/props/bench.png")
	s.offset = Vector2(0, -14)
	add_child(s)
	var body := StaticBody2D.new()
	Decoration._box(body, Vector2(34, 8))
	add_child(body)
	var light := Fx.make_light(Color(0.45, 1.0, 0.75), 50.0, 0.7)
	light.position = Vector2(-10, -22)
	add_child(light)
	reach = 30.0


func prompt() -> String:
	return "Brew"


func interact(_player: Player) -> void:
	var ui := get_tree().get_first_node_in_group("mixing_bench")
	if ui:
		ui.open()
