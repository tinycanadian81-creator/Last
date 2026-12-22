extends CanvasLayer
class_name QAHud

# Adaptive touch-friendly HUD for Samsung Galaxy Z Fold4 (folded cover & unfolded inner display).
# Always shows: LAST TANK VISUAL QA LAB, QA version, model, asset version, LOD, renderer, status.

signal prev_pressed
signal next_pressed
signal mode_toggled
signal variant_toggled
signal lod_cycled
signal cull_cycled
signal anim_toggled
signal light_cycled
signal turntable_toggled
signal reset_cam_pressed
signal drawer_toggled
signal model_selected(idx: int)
signal verdict_selected(verdict: String)
signal note_saved(text: String)
signal quick_tag_pressed(tag: String)
signal export_report_pressed

var _banner_label: Label
var _title_label: Label
var _metrics_label: Label
var _fps_label: Label
var _mode_btn: Button
var _variant_btn: Button
var _lod_btn: Button
var _cull_btn: Button
var _anim_btn: Button
var _light_btn: Button
var _spin_btn: Button
var _verdict_btns: Dictionary = {}
var _note_input: LineEdit
var _export_status_label: Label
var _drawer_panel: PanelContainer
var _model_list_box: VBoxContainer
var _drawer_btn: Button
var _model_btns: Array[Button] = []
var _font_regular: Font
var _font_bold: Font
var _suppress_note_signal: bool = false

func _ready() -> void:
	_font_regular = _load_font("res://fonts/DejaVuSans.ttf")
	_font_bold = _load_font("res://fonts/DejaVuSans-Bold.ttf")
	_build_ui()
	get_viewport().size_changed.connect(_sync_responsive_drawer)
	_sync_responsive_drawer()

func _load_font(path: String) -> Font:
	if ResourceLoader.exists(path):
		var f: Resource = ResourceLoader.load(path)
		if f is Font:
			return f as Font
	return ThemeDB.fallback_font

func _make_style(bg: Color, border: Color, radius: int = 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb

func _make_btn(text: String, min_w: float = 78.0, accent: Color = Color(0.18, 0.24, 0.32, 0.92), min_h: float = 48.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(min_w, min_h)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", _font_bold)
	b.add_theme_font_size_override("font_size", 13)
	b.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
	b.add_theme_stylebox_override("normal", _make_style(accent, Color(0.40, 0.50, 0.65, 0.75)))
	b.add_theme_stylebox_override("hover", _make_style(accent.lightened(0.12), Color(0.65, 0.78, 0.95, 0.9)))
	b.add_theme_stylebox_override("pressed", _make_style(accent.lightened(0.24), Color(0.85, 0.92, 1.0, 1.0)))
	return b

func _build_ui() -> void:
	# Top info bar
	var top_margin := MarginContainer.new()
	top_margin.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_margin.add_theme_constant_override("margin_left", 10)
	top_margin.add_theme_constant_override("margin_right", 10)
	top_margin.add_theme_constant_override("margin_top", 8)
	top_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top_margin)

	var top_panel := PanelContainer.new()
	top_panel.add_theme_stylebox_override("panel", _make_style(Color(0.06, 0.08, 0.11, 0.88), Color(0.28, 0.38, 0.52, 0.85), 10))
	top_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	top_margin.add_child(top_panel)

	var top_hb := HBoxContainer.new()
	top_hb.add_theme_constant_override("separation", 10)
	top_panel.add_child(top_hb)

	var text_vb := VBoxContainer.new()
	text_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_vb.add_theme_constant_override("separation", 2)
	top_hb.add_child(text_vb)

	_banner_label = Label.new()
	_banner_label.text = "LAST TANK VISUAL QA LAB  •  v%s  •  GL Compatibility / OpenGL ES 3.0" % QAMetrics.QA_VERSION
	_banner_label.add_theme_font_override("font", _font_bold)
	_banner_label.add_theme_font_size_override("font_size", 12)
	_banner_label.add_theme_color_override("font_color", Color(0.42, 0.78, 0.98))
	_banner_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_vb.add_child(_banner_label)

	_title_label = Label.new()
	_title_label.text = "Инициализация..."
	_title_label.add_theme_font_override("font", _font_bold)
	_title_label.add_theme_font_size_override("font_size", 15)
	_title_label.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
	_title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_vb.add_child(_title_label)

	_metrics_label = Label.new()
	_metrics_label.text = "Загрузка манифеста..."
	_metrics_label.add_theme_font_override("font", _font_regular)
	_metrics_label.add_theme_font_size_override("font_size", 12)
	_metrics_label.add_theme_color_override("font_color", Color(0.76, 0.85, 0.95))
	_metrics_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_vb.add_child(_metrics_label)

	_fps_label = Label.new()
	_fps_label.text = "-- FPS\n-- ms"
	_fps_label.custom_minimum_size = Vector2(92, 0)
	_fps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_fps_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_fps_label.add_theme_font_override("font", _font_bold)
	_fps_label.add_theme_font_size_override("font_size", 14)
	_fps_label.add_theme_color_override("font_color", Color(0.45, 0.92, 0.58))
	top_hb.add_child(_fps_label)

	# Bottom touch controls bar
	var bot_margin := MarginContainer.new()
	bot_margin.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bot_margin.add_theme_constant_override("margin_left", 8)
	bot_margin.add_theme_constant_override("margin_right", 8)
	bot_margin.add_theme_constant_override("margin_bottom", 8)
	bot_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bot_margin)

	var bot_panel := PanelContainer.new()
	bot_panel.add_theme_stylebox_override("panel", _make_style(Color(0.06, 0.08, 0.11, 0.88), Color(0.28, 0.38, 0.52, 0.85), 10))
	bot_margin.add_child(bot_panel)

	var row1 := HFlowContainer.new()
	row1.alignment = FlowContainer.ALIGNMENT_CENTER
	row1.add_theme_constant_override("h_separation", 6)
	row1.add_theme_constant_override("v_separation", 6)
	bot_panel.add_child(row1)

	var prev_btn := _make_btn("◀ Пред", 82.0, Color(0.16, 0.28, 0.40, 0.94))
	prev_btn.pressed.connect(func() -> void: prev_pressed.emit())
	row1.add_child(prev_btn)

	var next_btn := _make_btn("След ▶", 82.0, Color(0.16, 0.28, 0.40, 0.94))
	next_btn.pressed.connect(func() -> void: next_pressed.emit())
	row1.add_child(next_btn)

	_mode_btn = _make_btn("Рядом", 94.0)
	_mode_btn.pressed.connect(func() -> void: mode_toggled.emit())
	row1.add_child(_mode_btn)

	_variant_btn = _make_btn("OPT", 92.0, Color(0.15, 0.34, 0.50, 0.94))
	_variant_btn.pressed.connect(func() -> void: variant_toggled.emit())
	row1.add_child(_variant_btn)

	_lod_btn = _make_btn("LOD0", 72.0)
	_lod_btn.pressed.connect(func() -> void: lod_cycled.emit())
	row1.add_child(_lod_btn)

	_cull_btn = _make_btn("Cull: Авто", 98.0)
	_cull_btn.pressed.connect(func() -> void: cull_cycled.emit())
	row1.add_child(_cull_btn)

	_anim_btn = _make_btn("Аним: Вкл", 94.0)
	_anim_btn.pressed.connect(func() -> void: anim_toggled.emit())
	row1.add_child(_anim_btn)

	_light_btn = _make_btn("Свет: Студия", 110.0)
	_light_btn.pressed.connect(func() -> void: light_cycled.emit())
	row1.add_child(_light_btn)

	_spin_btn = _make_btn("Поворот", 84.0)
	_spin_btn.pressed.connect(func() -> void: turntable_toggled.emit())
	row1.add_child(_spin_btn)

	var reset_btn := _make_btn("Сброс", 74.0)
	reset_btn.pressed.connect(func() -> void: reset_cam_pressed.emit())
	row1.add_child(reset_btn)

	_drawer_btn = _make_btn("Отчёт / 18", 104.0, Color(0.26, 0.24, 0.44, 0.94))
	_drawer_btn.pressed.connect(func() -> void: drawer_toggled.emit())
	row1.add_child(_drawer_btn)

	# Collapsible side drawer: strict 3-state status + observations + export + 18-model list
	_drawer_panel = PanelContainer.new()
	_drawer_panel.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	_drawer_panel.offset_right = -10
	_drawer_panel.offset_top = 96
	_drawer_panel.offset_bottom = -132
	_drawer_panel.visible = false
	_drawer_panel.add_theme_stylebox_override("panel", _make_style(Color(0.05, 0.07, 0.10, 0.95), Color(0.35, 0.45, 0.62, 0.88), 10))
	add_child(_drawer_panel)

	var d_vb := VBoxContainer.new()
	d_vb.add_theme_constant_override("separation", 6)
	_drawer_panel.add_child(d_vb)

	var d_hdr := Label.new()
	d_hdr.text = "Статус теста (локально, офлайн)"
	d_hdr.add_theme_font_override("font", _font_bold)
	d_hdr.add_theme_font_size_override("font_size", 13)
	d_hdr.add_theme_color_override("font_color", Color(0.92, 0.95, 1.0))
	d_vb.add_child(d_hdr)

	var v_hb := HBoxContainer.new()
	v_hb.add_theme_constant_override("separation", 6)
	d_vb.add_child(v_hb)
	for pair in [
		[QAMetrics.STATUS_PASS, "PASS", Color(0.14, 0.46, 0.26, 0.96)],
		[QAMetrics.STATUS_FAIL, "FAIL", Color(0.56, 0.16, 0.16, 0.96)],
		[QAMetrics.STATUS_NOT_TESTED, "NOT TESTED", Color(0.32, 0.34, 0.38, 0.96)],
	]:
		var code: String = pair[0]
		var lbl: String = pair[1]
		var col: Color = pair[2]
		var vb := _make_btn(lbl, 64.0, col, 48.0)
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.pressed.connect(func() -> void: verdict_selected.emit(code))
		_verdict_btns[code] = vb
		v_hb.add_child(vb)

	_note_input = LineEdit.new()
	_note_input.placeholder_text = "Заметка / дефект по модели..."
	_note_input.custom_minimum_size = Vector2(0, 44.0)
	_note_input.add_theme_font_override("font", _font_regular)
	_note_input.add_theme_font_size_override("font_size", 13)
	_note_input.text_changed.connect(func(txt: String) -> void:
		if not _suppress_note_signal:
			note_saved.emit(txt)
	)
	d_vb.add_child(_note_input)

	var tag_flow := HFlowContainer.new()
	tag_flow.add_theme_constant_override("h_separation", 4)
	tag_flow.add_theme_constant_override("v_separation", 4)
	d_vb.add_child(tag_flow)
	for tag in ["Геометрия", "Текстура/UV", "Нормали/DS", "Анимация", "FPS"]:
		var t_str: String = tag
		var tb := _make_btn("+" + t_str, 64.0, Color(0.16, 0.22, 0.30, 0.92), 36.0)
		tb.add_theme_font_size_override("font_size", 11)
		tb.pressed.connect(func() -> void: quick_tag_pressed.emit(t_str))
		tag_flow.add_child(tb)

	var exp_btn := _make_btn("Экспорт отчёта (MD + JSON + Log)", 120.0, Color(0.18, 0.30, 0.44, 0.94), 48.0)
	exp_btn.pressed.connect(func() -> void: export_report_pressed.emit())
	d_vb.add_child(exp_btn)

	_export_status_label = Label.new()
	_export_status_label.text = ""
	_export_status_label.add_theme_font_override("font", _font_regular)
	_export_status_label.add_theme_font_size_override("font_size", 11)
	_export_status_label.add_theme_color_override("font_color", Color(0.62, 0.90, 0.68))
	_export_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d_vb.add_child(_export_status_label)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	d_vb.add_child(scroll)

	_model_list_box = VBoxContainer.new()
	_model_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_model_list_box.add_theme_constant_override("separation", 4)
	scroll.add_child(_model_list_box)

func _sync_responsive_drawer() -> void:
	if _drawer_panel == null:
		return
	var vp_w: float = get_viewport().get_visible_rect().size.x
	var w: float = clampf(vp_w * 0.42, 260.0, 360.0)
	w = minf(w, vp_w - 20.0)
	_drawer_panel.offset_left = -(w + 10.0)

func populate_models(models: Array) -> void:
	for ch in _model_list_box.get_children():
		ch.queue_free()
	_model_btns.clear()
	for i in models.size():
		var item: Dictionary = models[i]
		var b := _make_btn("%d. %s" % [i + 1, str(item["title"])], 200.0, Color(0.12, 0.16, 0.22, 0.92), 48.0)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var captured := i
		b.pressed.connect(func() -> void: model_selected.emit(captured))
		_model_list_box.add_child(b)
		_model_btns.append(b)

func toggle_drawer() -> void:
	_drawer_panel.visible = not _drawer_panel.visible

func set_export_status(msg: String) -> void:
	_export_status_label.text = msg

func update_fps(fps: float, frame_ms: float) -> void:
	_fps_label.text = "%d FPS\n%.1f ms" % [roundi(fps), frame_ms]
	if fps >= 50.0:
		_fps_label.add_theme_color_override("font_color", Color(0.45, 0.92, 0.58))
	elif fps >= 30.0:
		_fps_label.add_theme_color_override("font_color", Color(0.96, 0.80, 0.34))
	else:
		_fps_label.add_theme_color_override("font_color", Color(0.98, 0.42, 0.40))

func update_state(
	idx: int,
	total: int,
	title: String,
	category: String,
	metrics_text: String,
	overlap: bool,
	variant_label: String,
	has_uvfixed: bool,
	lod: int,
	cull_text: String,
	anim_on: bool,
	light_text: String,
	spin_on: bool,
	results: Dictionary,
	models: Array
) -> void:
	var cur_id: String = str((models[idx] as Dictionary)["id"])
	var cur_status: String = QAMetrics.get_status(results, cur_id)
	var cur_notes: String = QAMetrics.get_notes(results, cur_id)
	var mode_str: String = "Overlap" if overlap else "Side-by-Side"
	_title_label.text = "[%d/%d] %s (%s)  •  ORIG vs %s  •  LOD%d  •  %s  •  [%s]" % [
		idx + 1, total, title, category, variant_label, lod, mode_str, cur_status
	]
	_metrics_label.text = metrics_text
	_mode_btn.text = "Наложение" if overlap else "Рядом"
	_variant_btn.text = variant_label
	_variant_btn.disabled = not has_uvfixed
	_lod_btn.text = "LOD%d" % lod
	_cull_btn.text = "Cull: %s" % cull_text
	_anim_btn.text = "Аним: %s" % ("Вкл" if anim_on else "Выкл")
	_light_btn.text = "Свет: %s" % light_text
	_spin_btn.text = "Стоп" if spin_on else "Поворот"

	_suppress_note_signal = true
	if _note_input.text != cur_notes:
		_note_input.text = cur_notes
	_suppress_note_signal = false

	for k in _verdict_btns.keys():
		var vb: Button = _verdict_btns[k]
		var active: bool = (str(k) == cur_status)
		var base_col := Color(0.14, 0.46, 0.26, 0.96) if k == QAMetrics.STATUS_PASS else (
			Color(0.56, 0.16, 0.16, 0.96) if k == QAMetrics.STATUS_FAIL else Color(0.32, 0.34, 0.38, 0.96)
		)
		var border_col := Color(1.0, 1.0, 1.0, 1.0) if active else Color(0.42, 0.50, 0.62, 0.55)
		vb.add_theme_stylebox_override("normal", _make_style(base_col if active else base_col.darkened(0.35), border_col))

	for i in _model_btns.size():
		var item_id: String = str((models[i] as Dictionary)["id"])
		var iv: String = QAMetrics.get_status(results, item_id)
		var mark: String = " [PASS]" if iv == QAMetrics.STATUS_PASS else (" [FAIL]" if iv == QAMetrics.STATUS_FAIL else "")
		_model_btns[i].text = "%d. %s%s" % [i + 1, str((models[i] as Dictionary)["title"]), mark]
		var col := Color(0.20, 0.42, 0.65, 0.96) if i == idx else Color(0.12, 0.16, 0.22, 0.92)
		_model_btns[i].add_theme_stylebox_override("normal", _make_style(col, Color(0.42, 0.55, 0.72, 0.8)))
