extends Control
class_name LoadingOverlay

var _card: PanelContainer
var _title_lbl: Label
var _status_lbl: Label
var _bar: ProgressBar
var _last_vp: Vector2 = Vector2.ZERO

func _enter_tree() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var vp := get_viewport()
	if vp != null and not vp.size_changed.is_connected(_sync_layout):
		vp.size_changed.connect(_sync_layout)
	theme = UiThemeHelper.get_theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false

	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.025, 0.03, 0.04, 0.94)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	_card = PanelContainer.new()
	_card.custom_minimum_size = Vector2(440, 0)
	_card.add_theme_stylebox_override("panel", UiThemeHelper.make_panel_style(Color(0.06, 0.075, 0.095, 0.98), Color(0.95, 0.62, 0.18, 0.85), 12, 2))
	center.add_child(_card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	_card.add_child(vb)

	_title_lbl = Label.new()
	_title_lbl.text = "ЗАГРУЗКА ОПЕРАЦИИ..."
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_lbl.add_theme_font_size_override("font_size", 20)
	_title_lbl.add_theme_color_override("font_color", Color(1.0, 0.74, 0.28))
	vb.add_child(_title_lbl)

	_bar = ProgressBar.new()
	_bar.min_value = 0.0
	_bar.max_value = 100.0
	_bar.value = 15.0
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(0, 14)
	vb.add_child(_bar)

	_status_lbl = Label.new()
	_status_lbl.text = "Подготовка техники и маршрута..."
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_lbl.add_theme_font_size_override("font_size", 13)
	_status_lbl.add_theme_color_override("font_color", Color(0.76, 0.82, 0.88))
	vb.add_child(_status_lbl)

	_sync_layout()

func show_loading(title: String, status_text: String, pct: float) -> void:
	_title_lbl.text = title
	_status_lbl.text = status_text
	_bar.value = clampf(pct, 0.0, 100.0)
	visible = true
	_sync_layout()

func set_progress(status_text: String, pct: float) -> void:
	_status_lbl.text = status_text
	_bar.value = clampf(pct, 0.0, 100.0)

func hide_loading() -> void:
	visible = false

func _process(_delta: float) -> void:
	var vp := get_viewport()
	if vp != null:
		var s := vp.get_visible_rect().size
		if s != _last_vp and s.x > 64.0 and s.y > 64.0:
			_sync_layout()

func _sync_layout() -> void:
	var vp := get_viewport()
	if vp == null:
		return
	var s := vp.get_visible_rect().size
	if s.x <= 64.0 or s.y <= 64.0:
		return
	_last_vp = s
	anchor_left = 0.0
	anchor_top = 0.0
	anchor_right = 0.0
	anchor_bottom = 0.0
	position = Vector2.ZERO
	size = s
	if _card != null:
		_card.custom_minimum_size.x = minf(480.0, maxf(300.0, s.x - 40.0))
