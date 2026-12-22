extends Control
class_name BriefingModal

var _backdrop: ColorRect
var _title: Label
var _body: Label
var _btn: Button
var _on_confirm: Callable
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

	_backdrop = ColorRect.new()
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = Color(0.02, 0.025, 0.035, 0.72)
	add_child(_backdrop)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(560, 0)
	card.add_theme_stylebox_override("panel", UiThemeHelper.make_panel_style(Color(0.06, 0.075, 0.095, 0.96), Color(0.95, 0.60, 0.16, 0.85), 14, 2))
	center.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	card.add_child(vb)

	_title = Label.new()
	_title.text = "ОПЕРАТИВНЫЙ БРИФИНГ"
	_title.add_theme_font_size_override("font_size", 22)
	_title.add_theme_color_override("font_color", Color(1.0, 0.72, 0.25))
	vb.add_child(_title)

	_body = Label.new()
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.custom_minimum_size = Vector2(520, 0)
	_body.add_theme_font_size_override("font_size", 16)
	vb.add_child(_body)

	_btn = Button.new()
	_btn.text = "ПРИСТУПИТЬ К ЗАДАНИЮ"
	_btn.custom_minimum_size = Vector2(220, 48)
	UiThemeHelper.style_button(_btn, Color(0.76, 0.36, 0.08), Color(1.0, 0.72, 0.24), 16)
	_btn.pressed.connect(func():
		visible = false
		if _on_confirm.is_valid():
			_on_confirm.call()
	)
	vb.add_child(_btn)

func show_briefing(title_txt: String, body_txt: String, btn_txt: String = "ПРОДОЛЖИТЬ", on_confirm: Callable = Callable()) -> void:
	_title.text = title_txt
	_body.text = body_txt
	_btn.text = btn_txt
	_on_confirm = on_confirm
	visible = true
	_sync_layout()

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
