extends Node
## Chapter state that outlives a single life: the last campfire you rested
## at, what you've found, and a few counters for the end screen. Also does
## scene changes with a fade. An autoload.

signal flag_set(name: StringName)
signal toast(text: String, color: Color)
signal lore_found(title: String, body: String)

const TITLE_SCENE := "res://game/ui/menus/title_screen.tscn"
const CHAPTER_SCENE := "res://game/levels/gloamwood.tscn"
const SANDBOX_SCENE := "res://game/world/test_room.tscn"

var checkpoint := Vector2.INF
var flags: Dictionary[StringName, bool] = {}
var lore: Array[String] = []
var stats := {"time": 0.0, "slain": 0, "thrown": 0, "brewed_ml": 0.0, "deaths": 0, "harvested": 0}
var in_chapter := false

var _fade: ColorRect
var _fade_layer: CanvasLayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_fade_layer = CanvasLayer.new()
	_fade_layer.layer = 120
	add_child(_fade_layer)
	_fade = ColorRect.new()
	_fade.color = Color(0.02, 0.01, 0.03, 0.0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_layer.add_child(_fade)


func _process(delta: float) -> void:
	if in_chapter and not get_tree().paused:
		stats.time += delta


func new_chapter() -> void:
	checkpoint = Vector2.INF
	flags.clear()
	lore.clear()
	for k in stats:
		stats[k] = 0 if stats[k] is int else 0.0


func set_flag(flag: StringName) -> void:
	if not flags.get(flag, false):
		flags[flag] = true
		flag_set.emit(flag)


func has_flag(flag: StringName) -> bool:
	return flags.get(flag, false)


func notify(text: String, color := Color(0.95, 0.9, 0.75)) -> void:
	toast.emit(text, color)


func add_lore(title: String, body: String) -> void:
	if not title in lore:
		lore.append(title)
	lore_found.emit(title, body)


## Fades out, swaps scenes, fades back in.
func goto(path: String, fade_time := 0.6) -> void:
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, fade_time)
	await tw.finished
	get_tree().paused = false
	Engine.time_scale = 1.0
	get_tree().change_scene_to_file(path)
	await get_tree().process_frame
	await get_tree().process_frame
	var back := create_tween()
	back.tween_property(_fade, "color:a", 0.0, fade_time)


## A quick fade to black and back, calling `middle` while the screen is dark.
func blink(middle: Callable, fade_time := 0.4) -> void:
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, fade_time)
	await tw.finished
	middle.call()
	await get_tree().create_timer(0.25).timeout
	var back := create_tween()
	back.tween_property(_fade, "color:a", 0.0, fade_time)
