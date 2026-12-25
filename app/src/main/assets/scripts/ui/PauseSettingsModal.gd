extends Control
class_name PauseSettingsModal

signal resumed()
signal restart_requested()
signal main_menu_requested()
signal quality_cycled()
signal control_scheme_cycled()
signal haptics_toggled()
signal hud_opacity_changed(val: float)
signal sensitivity_changed(val: float)
signal zoom_changed(val: float)
signal bus_volume_changed(bus_name: String, val: float)

var _card: PanelContainer
var _scroll: ScrollContainer
var _weather_btn: Button
var _quality_btn: Button
var _ctrl_btn: Button
var _haptics_btn: Button
var _opacity_slider: HSlider
var _sens_slider: HSlider
var _zoom_slider: HSlider
var _sfx_slider: HSlider
var _amb_slider: HSlider
var _ui_slider: HSlider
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
	bg.color = Color(0.02, 0.025, 0.035, 0.78)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	_card = PanelContainer.new()
	_card.custom_minimum_size = Vector2(500, 0)
	_card.add_theme_stylebox_override("panel", UiThemeHelper.make_panel_style(Color(0.06, 0.075, 0.095, 0.96), Color(0.95, 0.60, 0.16, 0.8), 14, 2))
	center.add_child(_card)

	var outer_vb := VBoxContainer.new()
	outer_vb.add_theme_constant_override("separation", 10)
	_card.add_child(outer_vb)

	var hdr := Label.new()
	hdr.text = "ПАУЗА И НАСТРОЙКИ // LAST TANK"
	hdr.add_theme_font_size_override("font_size", 20)
	hdr.add_theme_color_override("font_color", Color(1.0, 0.72, 0.25))
	outer_vb.add_child(hdr)

	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.custom_minimum_size = Vector2(0, 320)
	outer_vb.add_child(_scroll)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 10)
	_scroll.add_child(vb)

	var w_lbl := Label.new()
	w_lbl.text = "Графика (погода в игре динамическая, с ветром):"
	vb.add_child(w_lbl)

	var wq_row := HBoxContainer.new()
	wq_row.add_theme_constant_override("separation", 8)
	vb.add_child(wq_row)

	_weather_btn = Button.new()
	_weather_btn.text = "ПОГОДА: ДИНАМИЧЕСКАЯ"
	_weather_btn.disabled = true
	_weather_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_weather_btn.custom_minimum_size = Vector2(0, 48)
	wq_row.add_child(_weather_btn)

	_quality_btn = Button.new()
	_quality_btn.text = "КАЧЕСТВО: СРЕДНЕЕ"
	_quality_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_quality_btn.custom_minimum_size = Vector2(0, 48)
	_quality_btn.pressed.connect(func():
		quality_cycled.emit()
	)
	wq_row.add_child(_quality_btn)

	var ctrl_row := HBoxContainer.new()
	ctrl_row.add_theme_constant_override("separation", 8)
	vb.add_child(ctrl_row)

	_ctrl_btn = Button.new()
	_ctrl_btn.text = "УПРАВЛ.: СТРЕЛКИ"
	_ctrl_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ctrl_btn.custom_minimum_size = Vector2(0, 48)
	_ctrl_btn.pressed.connect(func(): control_scheme_cycled.emit())
	ctrl_row.add_child(_ctrl_btn)

	_haptics_btn = Button.new()
	_haptics_btn.text = "ВИБРО: ВКЛ"
	_haptics_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_haptics_btn.custom_minimum_size = Vector2(0, 48)
	_haptics_btn.pressed.connect(func(): haptics_toggled.emit())
	ctrl_row.add_child(_haptics_btn)

	var aud_hdr := Label.new()
	aud_hdr.text = "ГРОМКОСТЬ ЗВУКА"
	aud_hdr.add_theme_font_size_override("font_size", 14)
	aud_hdr.add_theme_color_override("font_color", Color(1.0, 0.72, 0.25))
	vb.add_child(aud_hdr)

	_sfx_slider = _add_slider(vb, "SFX (выстрелы, мотор, взрывы):", 0.0, 1.0, 0.05, 0.85, func(v: float): bus_volume_changed.emit("SFX", v))
	_amb_slider = _add_slider(vb, "Эмбиент (ветер, дождь, буря):", 0.0, 1.0, 0.05, 0.65, func(v: float): bus_volume_changed.emit("Ambient", v))
	_ui_slider = _add_slider(vb, "UI (кнопки и гараж):", 0.0, 1.0, 0.05, 0.80, func(v: float): bus_volume_changed.emit("UI", v))

	_opacity_slider = _add_slider(vb, "Прозрачность кнопок:", 0.45, 1.0, 0.05, 0.94, func(v: float): hud_opacity_changed.emit(v))
	_sens_slider = _add_slider(vb, "Чувствительность прицела:", 0.4, 2.0, 0.1, 1.0, func(v: float): sensitivity_changed.emit(v))
	_zoom_slider = _add_slider(vb, "Дистанция камеры:", 20.0, 54.0, 1.0, 34.0, func(v: float): zoom_changed.emit(v))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	outer_vb.add_child(row)

	var btn_res := Button.new()
	btn_res.text = "ПРОДОЛЖИТЬ"
	btn_res.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_res.custom_minimum_size = Vector2(0, 48)
	UiThemeHelper.style_button(btn_res, Color(0.14, 0.46, 0.24), Color(0.45, 0.9, 0.55), 15)
	btn_res.pressed.connect(func(): resumed.emit())
	row.add_child(btn_res)

	var btn_rst := Button.new()
	btn_rst.text = "ЗАНОВО"
	btn_rst.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_rst.custom_minimum_size = Vector2(0, 48)
	btn_rst.pressed.connect(func(): restart_requested.emit())
	row.add_child(btn_rst)

	var btn_menu := Button.new()
	btn_menu.text = "В МЕНЮ"
	btn_menu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_menu.custom_minimum_size = Vector2(0, 48)
	UiThemeHelper.style_button(btn_menu, Color(0.48, 0.16, 0.14), Color(0.95, 0.45, 0.40), 15)
	btn_menu.pressed.connect(func(): main_menu_requested.emit())
	row.add_child(btn_menu)

	_sync_layout()

func _add_slider(parent: VBoxContainer, label_text: String, min_v: float, max_v: float, step_v: float, default_v: float, on_chg: Callable) -> HSlider:
	var lbl := Label.new()
	lbl.text = label_text
	lbl.add_theme_font_size_override("font_size", 14)
	parent.add_child(lbl)
	var sl := HSlider.new()
	sl.min_value = min_v
	sl.max_value = max_v
	sl.step = step_v
	sl.value = default_v
	sl.custom_minimum_size = Vector2(0, 36)
	sl.value_changed.connect(on_chg)
	parent.add_child(sl)
	return sl

func set_weather_label(w_mode: String) -> void:
	if _weather_btn != null:
		var rus := "ЯСНО"
		if w_mode == "rain":
			rus = "ЛИВЕНЬ И ВЕТЕР"
		elif w_mode == "ash_storm":
			rus = "ПЕПЕЛЬНАЯ БУРЯ"
		elif w_mode == "cloudy":
			rus = "ПАСМУРНО, ВЕТЕР"
		_weather_btn.text = "ПОГОДА СЕЙЧАС: " + rus + " (меняется сама)"

func set_quality_label(preset: String) -> void:
	if _quality_btn != null:
		_quality_btn.text = "КАЧЕСТВО: " + GraphicsQualityManager.get_preset_label(preset)

func set_control_scheme_label(scheme: String) -> void:
	if _ctrl_btn != null:
		_ctrl_btn.text = "УПРАВЛ.: " + ("ДЖОЙСТИК" if scheme == "joystick" else "СТРЕЛКИ")

func set_haptics_label(enabled: bool) -> void:
	if _haptics_btn != null:
		_haptics_btn.text = "ВИБРО: " + ("ВКЛ" if enabled else "ВЫКЛ")

func set_bus_volume_values(sfx: float, ambient: float, ui: float) -> void:
	if _sfx_slider != null:
		_sfx_slider.set_value_no_signal(sfx)
	if _amb_slider != null:
		_amb_slider.set_value_no_signal(ambient)
	if _ui_slider != null:
		_ui_slider.set_value_no_signal(ui)

func set_hud_opacity_value(v: float) -> void:
	if _opacity_slider != null:
		_opacity_slider.set_value_no_signal(v)

func set_zoom_value(v: float) -> void:
	if _zoom_slider != null:
		_zoom_slider.set_value_no_signal(v)

func set_sensitivity_value(v: float) -> void:
	if _sens_slider != null:
		_sens_slider.set_value_no_signal(v)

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
		_card.custom_minimum_size.x = minf(560.0, maxf(320.0, s.x - 40.0))
	if _scroll != null:
		_scroll.custom_minimum_size.y = clampf(s.y - 210.0, 200.0, 460.0)
