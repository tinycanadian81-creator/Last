extends RefCounted
class_name UiThemeHelper

static var _cached_theme: Theme = null
static var _cached_font: Font = null

static func get_font() -> Font:
	if _cached_font != null:
		return _cached_font
	var primary := FontFile.new()
	var err := primary.load_dynamic_font("res://fonts/DejaVuSans-Bold.ttf")
	var fallback := FontFile.new()
	var ferr := fallback.load_dynamic_font("res://fonts/DejaVuSans.ttf")
	if err == OK:
		if ferr == OK:
			primary.fallbacks = [fallback]
		_cached_font = primary
	elif ferr == OK:
		_cached_font = fallback
	else:
		_cached_font = ThemeDB.fallback_font
	return _cached_font

static func get_theme() -> Theme:
	if _cached_theme != null:
		return _cached_theme
	var t := Theme.new()
	var f := get_font()
	t.default_font = f
	t.default_font_size = 16

	var panel_sb := make_panel_style(Color(0.055, 0.07, 0.088, 0.92), Color(0.92, 0.56, 0.16, 0.45), 10, 2)
	t.set_stylebox("panel", "PanelContainer", panel_sb)
	t.set_stylebox("panel", "Panel", panel_sb)

	var btn_n := make_panel_style(Color(0.11, 0.145, 0.175, 0.94), Color(0.35, 0.45, 0.52, 0.55), 8, 2)
	var btn_h := make_panel_style(Color(0.16, 0.21, 0.25, 0.98), Color(0.96, 0.62, 0.18, 0.95), 8, 2)
	var btn_p := make_panel_style(Color(0.75, 0.36, 0.08, 0.96), Color(1.0, 0.72, 0.25, 1.0), 8, 2)
	var btn_d := make_panel_style(Color(0.07, 0.085, 0.1, 0.6), Color(0.25, 0.28, 0.32, 0.35), 8, 1)
	for s in ["normal", "focus"]:
		t.set_stylebox(s, "Button", btn_n)
	t.set_stylebox("hover", "Button", btn_h)
	t.set_stylebox("pressed", "Button", btn_p)
	t.set_stylebox("disabled", "Button", btn_d)
	t.set_color("font_color", "Button", Color(0.95, 0.96, 0.98))
	t.set_color("font_hover_color", "Button", Color(1.0, 0.92, 0.78))
	t.set_color("font_pressed_color", "Button", Color(1.0, 1.0, 1.0))
	t.set_color("font_disabled_color", "Button", Color(0.45, 0.5, 0.56))
	t.set_font_size("font_size", "Button", 16)

	t.set_color("font_color", "Label", Color(0.93, 0.95, 0.97))
	t.set_font_size("font_size", "Label", 16)

	var grabber_sb := make_panel_style(Color(0.95, 0.58, 0.14, 0.95), Color(1.0, 0.85, 0.55, 1.0), 8, 2)
	t.set_stylebox("slider", "HSlider", make_panel_style(Color(0.12, 0.15, 0.19, 1.0), Color(0.32, 0.38, 0.45, 0.6), 4, 1))
	t.set_stylebox("grabber_area", "HSlider", make_panel_style(Color(0.92, 0.52, 0.14, 0.95), Color(0.95, 0.58, 0.16, 1.0), 4, 0))
	t.set_stylebox("grabber_area_highlight", "HSlider", grabber_sb)

	var pb_bg := make_panel_style(Color(0.08, 0.1, 0.12, 0.95), Color(0.3, 0.36, 0.42, 0.5), 5, 1)
	var pb_fill := make_panel_style(Color(0.85, 0.42, 0.1, 0.96), Color(1.0, 0.68, 0.22, 1.0), 5, 0)
	t.set_stylebox("background", "ProgressBar", pb_bg)
	t.set_stylebox("fill", "ProgressBar", pb_fill)

	_cached_theme = t
	return t

static func make_panel_style(bg: Color, border: Color, radius: int = 8, border_w: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.corner_detail = 1
	sb.anti_aliasing = true
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return sb

static func style_button(btn: Button, bg: Color, border: Color, font_size: int = 16) -> void:
	var n := make_panel_style(bg, border, 8, 2)
	var h := make_panel_style(bg.lightened(0.14), border.lightened(0.18), 8, 2)
	var p := make_panel_style(bg.darkened(0.15), Color(1.0, 0.85, 0.5, 1.0), 8, 2)
	btn.add_theme_stylebox_override("normal", n)
	btn.add_theme_stylebox_override("focus", n)
	btn.add_theme_stylebox_override("hover", h)
	btn.add_theme_stylebox_override("pressed", p)
	btn.add_theme_font_size_override("font_size", font_size)
