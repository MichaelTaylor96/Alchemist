class_name Shrine
extends Interactable
## The goal of the chapter: the altar holding the Phoenix Ember.

var _ember: Sprite2D
var _light: PointLight2D
var _t := 0.0
var _taken := false


func _ready() -> void:
	var s := Sprite2D.new()
	s.texture = load("res://assets/art/props/shrine.png")
	s.offset = Vector2(0, -22)
	add_child(s)
	var body := StaticBody2D.new()
	Decoration._box(body, Vector2(30, 10))
	add_child(body)
	_ember = Sprite2D.new()
	_ember.texture = load("res://assets/art/props/phoenix_ember.png")
	_ember.hframes = 6
	_ember.position = Vector2(0, -40)
	var mat := CanvasItemMaterial.new()
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_ember.material = mat
	add_child(_ember)
	_light = Fx.make_light(Color(1.0, 0.55, 0.25), 170.0, 1.6, true)
	_light.position = Vector2(0, -40)
	add_child(_light)
	reach = 40.0


func prompt() -> String:
	return "Take the Phoenix Ember"


func can_interact(_player: Player) -> bool:
	return not _taken


func interact(_player: Player) -> void:
	_taken = true
	Sfx.ui(&"triumph")
	Fx.flash(Color(1.0, 0.8, 0.5), 0.8)
	Fx.burst(&"explosion", _ember.global_position, Color.WHITE, 1.2)
	Fx.shake(0.6)
	var tw := create_tween()
	tw.tween_property(_ember, "position:y", -70.0, 0.8).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(_ember, "modulate:a", 0.0, 0.8)
	tw.tween_interval(0.6)
	tw.tween_callback(func(): Game.set_flag(&"chapter_complete"))


func _process(delta: float) -> void:
	_t += delta
	_ember.frame = int(_t * 8.0) % 6
	if not _taken:
		_ember.position.y = -40 + sin(_t * 2.0) * 2.0
		if randf() < delta * 20.0:
			Fx.burst(&"fire", _ember.global_position + Vector2(0, 4), Color.WHITE, 0.4)
		if randf() < delta * 6.0:
			Fx.burst(&"magic", _ember.global_position, Color(1.0, 0.7, 0.3), 0.2)
	_light.energy = 1.5 + 0.2 * sin(_t * 5.0)
