class_name FlaskPickup
extends Area2D
## A spare empty flask lying in the world. Walk over it to pick it up.

const MAX_FLASKS := 5

var _sprite: Sprite2D
var _t := randf() * 5.0


func _ready() -> void:
	_sprite = Sprite2D.new()
	_sprite.texture = load("res://assets/art/props/flask_pickup.png")
	_sprite.offset = Vector2(0, -8)
	add_child(_sprite)
	var light := Fx.make_light(Color(0.7, 0.9, 1.0), 26.0, 0.7)
	light.position = Vector2(0, -8)
	add_child(light)
	var shape := CollisionShape2D.new()
	var c := CircleShape2D.new()
	c.radius = 8.0
	shape.shape = c
	add_child(shape)
	body_entered.connect(_on_body)


func _process(delta: float) -> void:
	_t += delta
	_sprite.position.y = sin(_t * 3.0) * 1.5


func _on_body(body: Node) -> void:
	if body is Player:
		var inv: Inventory = body.get_node("Inventory")
		if inv.vessels.size() >= MAX_FLASKS:
			return
		inv.add_flask()
		Fx.burst(&"harvest", global_position + Vector2(0, -8), Color(0.7, 0.9, 1.0))
		Sfx.play(&"pickup", global_position)
		Game.notify("Found an empty flask (%d carried)" % inv.vessels.size(), Color(0.75, 0.9, 1.0))
		queue_free()
