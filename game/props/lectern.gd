class_name Lectern
extends Interactable
## A reading stand with a page of notes. Reading it shows the page.

var title := ""
var body := ""
var _read := false
var _glint: PointLight2D


static func create(page: Dictionary) -> Lectern:
	var l := Lectern.new()
	l.title = page.get("title", "")
	l.body = page.get("body", "")
	return l


func _ready() -> void:
	var s := Sprite2D.new()
	s.texture = load("res://assets/art/props/lectern.png")
	s.offset = Vector2(0, -10)
	add_child(s)
	var b := StaticBody2D.new()
	Decoration._box(b, Vector2(8, 5))
	add_child(b)
	_glint = Fx.make_light(Color(1.0, 0.9, 0.6), 34.0, 0.8)
	_glint.position = Vector2(0, -16)
	add_child(_glint)


func prompt() -> String:
	return "Read"


func interact(_player: Player) -> void:
	Sfx.ui(&"page")
	Game.add_lore(title, body)
	if not _read:
		_read = true
		_glint.energy = 0.35


func _process(_delta: float) -> void:
	if not _read and randf() < 0.05:
		Fx.burst(&"magic", global_position + Vector2(randf_range(-5, 5), -14), Color(1.0, 0.85, 0.5), 0.15)
