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
signal render_scale_changed(val: float)
signal shadow_dist_changed(val: float)
signal brightness_changed(val: float)
signal view_dist_changed(val: float)
signal button_scale_changed(val: float)
signal button_layout_cycled()
signal pixel_size_changed(val: float)

var _card: PanelContainer
var _tabs: TabContainer
var _weather_btn: Button
var _quality_btn: Button
var _ctrl_btn: Button
var _haptics_btn: Button
var _layout_btn: Button
var _opacity_slider: HSlider
var _sens_slider: HSlider
var _zoom_slider: HSlider
var _sfx_slider: HSlider
var _amb_slider: HSlider
var _ui_slider: HSlider
var _render_slider: HSlider
var _shadow_slider: HSlider
var _bright_slider: HSlider
var _view_slider: HSlider
var _btn_scale_slider: HSlider
var _pixel_slider: HSlider
var _last_vp: Vector2 = Vector2.ZERO

func _enter_tree() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _page(title: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = title
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 10)
	scroll.add_child(vb)
	_tabs.add_child(scroll)
	return vb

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
	bg.color = Color(0.02, 0.025, 0.035, 0.82)
	add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	_card = PanelContainer.new()
	_card.custom_minimum_size = Vector2(560, 0)
	_card.add_theme_stylebox_override("panel", UiThemeHelper.make_panel_style(Color(0.05, 0.06, 0.08, 0.97), Color(0.95, 0.55, 0.12, 0.9), 16, 2))
	center.add_child(_card)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 10)
	_card.add_child(outer)
	var hdr := Label.new()
	hdr.text = "НАСТРОЙКИ // LAST TANK"
	hdr.add_theme_font_size_override("font_size", 24)
	hdr.add_theme_color_override("font_color", Color(1.0, 0.72, 0.25))
	outer.add_child(hdr)
	_tabs = TabContainer.new()
	_tabs.custom_minimum_size = Vector2(0, 360)
	outer.add_child(_tabs)

	# --- Graphics tab ---
	var gfx := _page("ГРАФИКА")
	_quality_btn = Button.new()
	_quality_btn.text = "КАЧЕСТВО: СРЕДНЕЕ"
	_quality_btn.custom_minimum_size = Vector2(0, 50)
	_quality_btn.pressed.connect(func(): quality_cycled.emit())
	gfx.add_child(_quality_btn)
	_render_slider = _add_slider(gfx, "Разрешение рендера (меньше = быстрее, аналог FSR):", 0.5, 1.0, 0.05, 0.9, func(v: float): render_scale_changed.emit(v))
	_shadow_slider = _add_slider(gfx, "Дальность теней, м:", 0.0, 140.0, 5.0, 80.0, func(v: float): shadow_dist_changed.emit(v))
	_bright_slider = _add_slider(gfx, "Яркость освещения:", 0.6, 1.5, 0.05, 1.0, func(v: float): brightness_changed.emit(v))
	_view_slider = _add_slider(gfx, "Дальность прорисовки, м:", 160.0, 420.0, 10.0, 380.0, func(v: float): view_dist_changed.emit(v))
	_pixel_slider = _add_slider(gfx, "Пиксельный стиль RESTAND (0 = выкл):", 0.0, 6.0, 1.0, 0.0, func(v: float): pixel_size_changed.emit(v))
	var renderer_btn := Button.new()
	renderer_btn.custom_minimum_size = Vector2(0, 50)
	renderer_btn.text = _renderer_label()
	renderer_btn.pressed.connect(func():
		var next := "gl_compatibility" if _saved_renderer() == "mobile" else "mobile"
		var f := FileAccess.open("user://rendering_method.txt", FileAccess.WRITE)
		if f != null:
			f.store_string(next)
			f.close()
		renderer_btn.text = _renderer_label() + " — ЗАКРОЙ И ОТКРОЙ ИГРУ"
	)
	gfx.add_child(renderer_btn)
	_weather_btn = Button.new()
	_weather_btn.text = "ПОГОДА: ДИНАМИЧЕСКАЯ"
	_weather_btn.disabled = true
	_weather_btn.custom_minimum_size = Vector2(0, 44)
	gfx.add_child(_weather_btn)

	# --- Sound tab ---
	var snd := _page("ЗВУК")
	_sfx_slider = _add_slider(snd, "Эффекты (выстрелы, мотор, взрывы):", 0.0, 1.0, 0.05, 0.85, func(v: float): bus_volume_changed.emit("SFX", v))
	_amb_slider = _add_slider(snd, "Эмбиент (ветер, дождь, зомби):", 0.0, 1.0, 0.05, 0.65, func(v: float): bus_volume_changed.emit("Ambient", v))
	_ui_slider = _add_slider(snd, "Интерфейс:", 0.0, 1.0, 0.05, 0.80, func(v: float): bus_volume_changed.emit("UI", v))

	# --- Controls tab ---
	var ctl := _page("УПРАВЛЕНИЕ")
	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 8)
	ctl.add_child(row1)
	_ctrl_btn = Button.new()
	_ctrl_btn.text = "УПРАВЛ.: СТРЕЛКИ"
	_ctrl_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ctrl_btn.custom_minimum_size = Vector2(0, 50)
	_ctrl_btn.pressed.connect(func(): control_scheme_cycled.emit())
	row1.add_child(_ctrl_btn)
	_layout_btn = Button.new()
	_layout_btn.text = "РАСКЛАДКА: СТАНДАРТ"
	_layout_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_layout_btn.custom_minimum_size = Vector2(0, 50)
	_layout_btn.pressed.connect(func(): button_layout_cycled.emit())
	row1.add_child(_layout_btn)
	_haptics_btn = Button.new()
	_haptics_btn.text = "ВИБРО: ВКЛ"
	_haptics_btn.custom_minimum_size = Vector2(0, 50)
	_haptics_btn.pressed.connect(func(): haptics_toggled.emit())
	ctl.add_child(_haptics_btn)
	_btn_scale_slider = _add_slider(ctl, "Размер кнопок:", 0.75, 1.35, 0.05, 1.0, func(v: float): button_scale_changed.emit(v))
	_opacity_slider = _add_slider(ctl, "Прозрачность кнопок:", 0.45, 1.0, 0.05, 0.94, func(v: float): hud_opacity_changed.emit(v))
	_sens_slider = _add_slider(ctl, "Чувствительность прицела:", 0.4, 2.0, 0.1, 1.0, func(v: float): sensitivity_changed.emit(v))
	_zoom_slider = _add_slider(ctl, "Дистанция камеры:", 20.0, 54.0, 1.0, 34.0, func(v: float): zoom_changed.emit(v))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	outer.add_child(row)
	var btn_res := Button.new()
	btn_res.text = "ПРОДОЛЖИТЬ"
	btn_res.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_res.custom_minimum_size = Vector2(0, 52)
	UiThemeHelper.style_button(btn_res, Color(0.14, 0.46, 0.24), Color(0.45, 0.9, 0.55), 16)
	btn_res.pressed.connect(func(): resumed.emit())
	row.add_child(btn_res)
	var btn_rst := Button.new()
	btn_rst.text = "ЗАНОВО"
	btn_rst.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_rst.custom_minimum_size = Vector2(0, 52)
	btn_rst.pressed.connect(func(): restart_requested.emit())
	row.add_child(btn_rst)
	var btn_menu := Button.new()
	btn_menu.text = "В МЕНЮ"
	btn_menu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_menu.custom_minimum_size = Vector2(0, 52)
	UiThemeHelper.style_button(btn_menu, Color(0.48, 0.16, 0.14), Color(0.95, 0.45, 0.40), 16)
	btn_menu.pressed.connect(func(): main_menu_requested.emit())
	row.add_child(btn_menu)
	_sync_layout()

func _add_slider(parent: VBoxContainer, label_text: String, min_v: float, max_v: float, step_v: float, default_v: float, on_chg: Callable) -> HSlider:
	var lbl := Label.new()
	lbl.text = label_text
	lbl.add_theme_font_size_override("font_size", 15)
	parent.add_child(lbl)
	var sl := HSlider.new()
	sl.min_value = min_v
	sl.max_value = max_v
	sl.step = step_v
	sl.value = default_v
	sl.custom_minimum_size = Vector2(0, 38)
	sl.value_changed.connect(on_chg)
	parent.add_child(sl)
	return sl

func _saved_renderer() -> String:
	if FileAccess.file_exists("user://rendering_method.txt"):
		var f := FileAccess.open("user://rendering_method.txt", FileAccess.READ)
		if f != null:
			var v := f.get_as_text().strip_edges()
			f.close()
			if v == "mobile":
				return "mobile"
	return "gl_compatibility"

func _renderer_label() -> String:
	var current := RenderingServer.get_current_rendering_method()
	var cur_name := "VULKAN" if current == "mobile" else "GL"
	var sel_name := "VULKAN" if _saved_renderer() == "mobile" else "GL"
	return "РЕНДЕР: СЕЙЧАС " + cur_name + ", ВЫБРАН " + sel_name + " (нажми, чтобы сменить)"

func set_weather_label(w_mode: String) -> void:
	if _weather_btn != null:
		var rus := "ЯСНО"
		if w_mode == "rain": rus = "ЛИВЕНЬ И ВЕТЕР"
		elif w_mode == "ash_storm": rus = "ПЕПЕЛЬНАЯ БУРЯ"
		elif w_mode == "cloudy": rus = "ПАСМУРНО, ВЕТЕР"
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

func set_layout_label(mirrored: bool) -> void:
	if _layout_btn != null:
		_layout_btn.text = "РАСКЛАДКА: " + ("ЗЕРКАЛЬНАЯ" if mirrored else "СТАНДАРТ")

func set_bus_volume_values(sfx: float, ambient: float, ui: float) -> void:
	if _sfx_slider != null: _sfx_slider.set_value_no_signal(sfx)
	if _amb_slider != null: _amb_slider.set_value_no_signal(ambient)
	if _ui_slider != null: _ui_slider.set_value_no_signal(ui)

func set_hud_opacity_value(v: float) -> void:
	if _opacity_slider != null: _opacity_slider.set_value_no_signal(v)

func set_zoom_value(v: float) -> void:
	if _zoom_slider != null: _zoom_slider.set_value_no_signal(v)

func set_sensitivity_value(v: float) -> void:
	if _sens_slider != null: _sens_slider.set_value_no_signal(v)

func set_graphics_values(render_scale: float, shadow_dist: float, brightness: float, view_dist: float) -> void:
	if _render_slider != null: _render_slider.set_value_no_signal(render_scale)
	if _shadow_slider != null: _shadow_slider.set_value_no_signal(shadow_dist)
	if _bright_slider != null: _bright_slider.set_value_no_signal(brightness)
	if _view_slider != null: _view_slider.set_value_no_signal(view_dist)

func set_pixel_size_value(v: float) -> void:
	if _pixel_slider != null: _pixel_slider.set_value_no_signal(v)

func set_button_scale_value(v: float) -> void:
	if _btn_scale_slider != null: _btn_scale_slider.set_value_no_signal(v)

func _process(_delta: float) -> void:
	var vp := get_viewport()
	if vp != null:
		var s := vp.get_visible_rect().size
		if s != _last_vp and s.x > 64.0 and s.y > 64.0:
			_sync_layout()

func _sync_layout() -> void:
	var vp := get_viewport()
	if vp == null: return
	var s := vp.get_visible_rect().size
	if s.x <= 64.0 or s.y <= 64.0: return
	_last_vp = s
	anchor_left = 0.0
	anchor_top = 0.0
	anchor_right = 0.0
	anchor_bottom = 0.0
	position = Vector2.ZERO
	size = s
	if _card != null:
		_card.custom_minimum_size.x = minf(600.0, maxf(340.0, s.x - 40.0))
	if _tabs != null:
		_tabs.custom_minimum_size.y = clampf(s.y - 230.0, 220.0, 480.0)
