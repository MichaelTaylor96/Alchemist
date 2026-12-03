class_name PauseMenu
extends CanvasLayer
## Esc pauses the chapter: resume, see the controls, or quit to the title.

var _root: Control
var _open := false


func _ready() -> void:
	layer = 115
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UiTheme.get_theme()
	_root.visible = false
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.01, 0.04, 0.7)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.custom_minimum_size = Vector2(200, 0)
	box.position = Vector2(-100, -90)
	box.add_theme_constant_override("separation", 6)
	_root.add_child(box)
	var title := Label.new()
	title.text = "Paused"
	title.add_theme_font_override("font", UiTheme.TITLE_FONT)
	title.add_theme_font_size_override("font_size", 32)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	for item in [["Resume", _close], ["Controls", _controls], ["Quit to title", _quit]]:
		var b := Button.new()
		b.text = item[0]
		b.pressed.connect(item[1])
		box.add_child(b)
	var help := Label.new()
	help.name = "Help"
	help.visible = false
	help.text = UiTheme.CONTROLS_TEXT
	help.add_theme_font_size_override("font_size", 8)
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(help)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		var bench := get_tree().get_first_node_in_group("mixing_bench")
		if bench and bench.visible:
			return
		if _open:
			_close()
		else:
			_show()
		get_viewport().set_input_as_handled()


func _show() -> void:
	_open = true
	_root.visible = true
	get_tree().paused = true
	Sfx.ui(&"click")


func _close() -> void:
	_open = false
	_root.visible = false
	get_tree().paused = false
	Sfx.ui(&"click")


func _controls() -> void:
	var help: Label = _root.find_child("Help", true, false)
	help.visible = not help.visible


func _quit() -> void:
	_close()
	Game.goto(Game.TITLE_SCENE)
