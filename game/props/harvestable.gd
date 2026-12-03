class_name Harvestable
extends Interactable
## A material growing in the world. Harvesting it renders it into an
## ingredient for your pouch (a stand-in for a later processing step).

## kind -> [material name, ingredient path, mL, art, light colour, reusable]
const KINDS := {
	&"ember": ["Emberbloom", "res://data/ingredients/ember_tincture.tres", 40.0, "plant_ember", Color(1.0, 0.55, 0.2), false],
	&"frost": ["Frostlily", "res://data/ingredients/rime_dust.tres", 40.0, "plant_frost", Color(0.55, 0.8, 1.0), false],
	&"moon": ["Moonpetal", "res://data/ingredients/aether_dew.tres", 30.0, "plant_moon", Color(0.75, 0.5, 1.0), false],
	&"heart": ["Heartmoss", "res://data/ingredients/mending_draught.tres", 40.0, "plant_heart", Color(1.0, 0.4, 0.45), false],
	&"gale": ["Galepod", "res://data/ingredients/gale_spore.tres", 30.0, "plant_gale", Color(0.8, 0.9, 0.7), false],
	&"bog": ["Bog Puffball", "res://data/ingredients/marsh_vapor.tres", 40.0, "plant_gale", Color(0.5, 0.9, 0.35), false],
	&"spark": ["Spark Quartz", "res://data/ingredients/spark_salt.tres", 30.0, "crystal_spark", Color(1.0, 0.9, 0.4), false],
	&"brine": ["Saltwell", "res://data/ingredients/brine.tres", 60.0, "", Color(0.5, 0.8, 0.9), true],
}

var kind: StringName
var picked := false
var _sprite: Sprite2D
var _light: PointLight2D
var _t := randf() * 10.0


static func create(k: StringName) -> Harvestable:
	var h := Harvestable.new()
	h.kind = k
	return h


func _info() -> Array:
	return KINDS[kind]


func _ready() -> void:
	var info := _info()
	if info[3] != "":
		_sprite = Sprite2D.new()
		_sprite.texture = load("res://assets/art/props/%s.png" % info[3])
		if _sprite.texture.get_width() == 32:
			_sprite.hframes = 2
		_sprite.offset = Vector2(0, -_sprite.texture.get_height() / 2.0 + 2)
		if kind == &"bog":
			_sprite.modulate = Color(0.7, 1.0, 0.55)
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://game/fx/sway.gdshader")
		mat.set_shader_parameter("amount", 0.8)
		mat.set_shader_parameter("speed", 1.6)
		_sprite.material = mat
		add_child(_sprite)
	_light = Fx.make_light(info[4], 28.0, 0.8)
	_light.position = Vector2(0, -8)
	add_child(_light)
	if kind == &"brine":
		var body := StaticBody2D.new()
		Decoration._box(body, Vector2(14, 6))
		add_child(body)
		reach = 26.0


func prompt() -> String:
	var info := _info()
	return "Draw from the %s" % info[0] if kind == &"brine" else "Harvest %s" % info[0]


func can_interact(_player: Player) -> bool:
	return not picked


func interact(player: Player) -> void:
	var info := _info()
	var ingredient: Ingredient = load(info[1])
	var inv: Inventory = player.get_node("Inventory")
	inv.add_ingredient(ingredient, info[2])
	Game.stats.harvested += 1
	Fx.burst(&"harvest", global_position + Vector2(0, -8), info[4])
	Sfx.play(&"harvest", global_position)
	Game.notify("%s  →  %s +%s" % [info[0], ingredient.display_name, Volume.format(info[2])], info[4].lightened(0.3))
	Fx.popup(global_position + Vector2(0, -20), "+%s" % Volume.format(info[2]), info[4].lightened(0.4))
	if not info[5]:
		picked = true
		remove_from_group("interactables")
		var tw := create_tween()
		tw.tween_property(self, "scale", Vector2(1.3, 0.4), 0.12)
		tw.tween_property(self, "modulate:a", 0.0, 0.25)
		tw.tween_callback(queue_free)


func _process(delta: float) -> void:
	_t += delta
	if _sprite and _sprite.hframes == 2:
		_sprite.frame = int(_t * 1.5) % 2
	if not picked:
		_light.energy = 0.7 + 0.25 * sin(_t * 2.0)
	if kind == &"brine":
		queue_redraw()
	elif kind == &"bog" and randf() < delta * 2.0:
		Fx.burst(&"steam", global_position + Vector2(0, -6), Color.WHITE, 0.5)


func _draw() -> void:
	if kind != &"brine":
		return
	# A small spring pool, rimmed with salt crust.
	draw_set_transform(Vector2(0, -3), 0.0, Vector2(1.0, 0.55))
	draw_circle(Vector2.ZERO, 11.0, Color(0.85, 0.88, 0.8))
	draw_circle(Vector2.ZERO, 9.5, Color(0.12, 0.3, 0.38))
	draw_circle(Vector2.ZERO, 8.0, Color(0.2, 0.45, 0.55))
	var r := 3.0 + fmod(_t * 3.0, 5.0)
	draw_arc(Vector2.ZERO, r, 0, TAU, 20, Color(0.7, 0.95, 1.0, 0.6 - r / 10.0), 1.0)
	draw_circle(Vector2(-3, -3), 1.5, Color(0.9, 1.0, 1.0, 0.6))
	draw_set_transform(Vector2.ZERO)
