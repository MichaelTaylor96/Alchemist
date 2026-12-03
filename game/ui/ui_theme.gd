class_name UiTheme
## The game's shared look for menus and HUD: pixel fonts, dark parchment
## panels with gold trim, and button states.

const BODY_FONT := preload("res://assets/fonts/PixelifySans.ttf")
const TITLE_FONT := preload("res://assets/fonts/Jersey10-Regular.ttf")
const SMALL_FONT := preload("res://assets/fonts/Silkscreen-Regular.ttf")

const INK := Color(0.93, 0.88, 0.76)
const GOLD := Color(0.86, 0.68, 0.32)
const PANEL := Color(0.07, 0.05, 0.09, 0.92)

const CONTROLS_TEXT := "WASD  move     Space  dodge     E  use\nLeft click  throw     Right click  pour     Q  drink\n1-5  pick flask     Esc  pause"

static var _theme: Theme


static func panel_box(fill := PANEL, border := GOLD, width := 1) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(2)
	s.content_margin_left = 6
	s.content_margin_right = 6
	s.content_margin_top = 4
	s.content_margin_bottom = 4
	s.shadow_color = Color(0, 0, 0, 0.5)
	s.shadow_size = 3
	return s


static func get_theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font = BODY_FONT
	t.default_font_size = 12
	t.set_color("font_color", "Label", INK)
	t.set_color("font_outline_color", "Label", Color(0.02, 0.01, 0.03))
	t.set_constant("outline_size", "Label", 4)
	t.set_stylebox("normal", "Button", panel_box(Color(0.1, 0.07, 0.12, 0.9), Color(0.45, 0.35, 0.22)))
	t.set_stylebox("hover", "Button", panel_box(Color(0.2, 0.13, 0.15, 0.95), GOLD))
	t.set_stylebox("pressed", "Button", panel_box(Color(0.3, 0.18, 0.12, 0.95), Color(1.0, 0.85, 0.5)))
	t.set_stylebox("focus", "Button", panel_box(Color(0.2, 0.13, 0.15, 0.95), GOLD))
	t.set_stylebox("disabled", "Button", panel_box(Color(0.06, 0.05, 0.07, 0.7), Color(0.25, 0.22, 0.2)))
	t.set_color("font_color", "Button", INK)
	t.set_color("font_hover_color", "Button", Color(1.0, 0.92, 0.7))
	t.set_color("font_pressed_color", "Button", Color(1.0, 0.85, 0.5))
	t.set_color("font_disabled_color", "Button", Color(0.5, 0.45, 0.4))
	t.set_font_size("font_size", "Button", 12)
	t.set_stylebox("panel", "PanelContainer", panel_box())
	t.set_stylebox("panel", "Panel", panel_box())
	_theme = t
	return t
