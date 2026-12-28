extends Control
class_name MainMenuUI

signal start_campaign(vehicle_id: String)
signal open_garage()
signal open_base()
signal open_missions()
signal open_settings()

var _selected_vehicle: String = "btr80a"
var _veh_grid: GridContainer
var _veh_buttons: Dictionary = {}
var _play_btn: Button
var _garage_btn: Button
var _base_btn: Button
var _missions_btn: Button
var _wallet_lbl: Label
var _stats_lbl: Label
var _last_vp: Vector2 = Vector2.ZERO
var _margin: MarginContainer
var _right_card: PanelContainer

func _enter_tree() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var vp := get_viewport()
	if vp != null and not vp.size_changed.is_connected(_sync_layout):
		vp.size_changed.connect(_sync_layout)
	theme = UiThemeHelper.get_theme()
	mouse_filter = Control.MOUSE_FILTER_STOP

	var overlay := ColorRect.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.color = Color(0.02, 0.03, 0.045, 0.34)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(overlay)

	_margin = MarginContainer.new()
	_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_margin.add_theme_constant_override("margin_left", 32)
	_margin.add_theme_constant_override("margin_right", 32)
	_margin.add_theme_constant_override("margin_top", 22)
	_margin.add_theme_constant_override("margin_bottom", 22)
	add_child(_margin)

	var root_hb := HBoxContainer.new()
	root_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_hb.add_theme_constant_override("separation", 24)
	_margin.add_child(root_hb)

	var left_col := VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_col.alignment = BoxContainer.ALIGNMENT_END
	left_col.add_theme_constant_override("separation", 10)
	root_hb.add_child(left_col)

	var tag := Label.new()
	tag.text = "МИАСС • ЗОМБИ-АПОКАЛИПСИС • v1.4"
	tag.add_theme_font_size_override("font_size", 14)
	tag.add_theme_color_override("font_color", Color(1.0, 0.72, 0.24))
	left_col.add_child(tag)

	var title := Label.new()
	title.text = "LAST TANK"
	title.add_theme_font_size_override("font_size", 76)
	title.add_theme_color_override("font_color", Color(0.98, 0.98, 0.99))
	left_col.add_child(title)

	var sub := Label.new()
	sub.text = "Город горит. Дождь смывает кровь с проспекта. Один БТР между живыми и мёртвыми."
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.add_theme_font_size_override("font_size", 16)
	sub.add_theme_color_override("font_color", Color(0.86, 0.90, 0.94))
	left_col.add_child(sub)

	var ctrl_hint := Label.new()
	ctrl_hint.text = "Управление: стрелки ◀▶ / джойстик | тап по полю — прицел | красная кнопка — ОГОНЬ (ищите зелёные ящики и площадку ремонта на базе!)"
	ctrl_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ctrl_hint.add_theme_font_size_override("font_size", 13)
	ctrl_hint.add_theme_color_override("font_color", Color(0.72, 0.78, 0.84))
	left_col.add_child(ctrl_hint)

	var menu_items := [
		["НОВАЯ ИГРА", func(): start_campaign.emit(_selected_vehicle)],
		["ЗАГРУЗИТЬ", func(): open_missions.emit()],
		["НАСТРОЙКИ", func(): open_settings.emit()],
		["ГАРАЖ", func(): open_garage.emit()],
		["БАЗА", func(): open_base.emit()],
	]
	for item in menu_items:
		var mb := Button.new()
		mb.text = item[0]
		mb.alignment = HORIZONTAL_ALIGNMENT_LEFT
		mb.custom_minimum_size = Vector2(340, 52)
		mb.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		var n := UiThemeHelper.make_panel_style(Color(0.02, 0.03, 0.04, 0.55), Color(1, 1, 1, 0.0), 4, 0)
		n.border_width_left = 5
		n.border_color = Color(0.95, 0.55, 0.12, 0.0)
		var h := UiThemeHelper.make_panel_style(Color(0.95, 0.55, 0.12, 0.92), Color(1, 1, 1, 0.0), 4, 0)
		h.border_width_left = 5
		h.border_color = Color(1, 1, 1, 1)
		mb.add_theme_stylebox_override("normal", n)
		mb.add_theme_stylebox_override("focus", n)
		mb.add_theme_stylebox_override("hover", h)
		mb.add_theme_stylebox_override("pressed", h)
		mb.add_theme_font_size_override("font_size", 26)
		mb.add_theme_color_override("font_color", Color(0.96, 0.97, 0.98))
		mb.add_theme_color_override("font_hover_color", Color(0.05, 0.04, 0.03))
		mb.pressed.connect(item[1])
		left_col.add_child(mb)

	_right_card = PanelContainer.new()
	_right_card.custom_minimum_size = Vector2(430, 0)
	_right_card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_right_card.add_theme_stylebox_override("panel", UiThemeHelper.make_panel_style(Color(0.055, 0.07, 0.09, 0.94), Color(0.95, 0.60, 0.16, 0.88), 14, 2))
	root_hb.add_child(_right_card)

	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 10)
	_right_card.add_child(rv)

	var hdr_hb := HBoxContainer.new()
	rv.add_child(hdr_hb)

	var ch_lbl := Label.new()
	ch_lbl.text = "ВЫБОР ТЕХНИКИ"
	ch_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ch_lbl.add_theme_font_size_override("font_size", 17)
	ch_lbl.add_theme_color_override("font_color", Color(1.0, 0.72, 0.26))
	hdr_hb.add_child(ch_lbl)

	_wallet_lbl = Label.new()
	_wallet_lbl.text = "0 КР | 0 ЛОМ"
	_wallet_lbl.add_theme_font_size_override("font_size", 13)
	_wallet_lbl.add_theme_color_override("font_color", Color(0.86, 0.94, 0.88))
	hdr_hb.add_child(_wallet_lbl)

	_veh_grid = GridContainer.new()
	_veh_grid.columns = 2
	_veh_grid.add_theme_constant_override("h_separation", 8)
	_veh_grid.add_theme_constant_override("v_separation", 8)
	rv.add_child(_veh_grid)

	for v_id in UpgradeData.VEHICLE_ORDER:
		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 48)
		btn.pressed.connect((func(id: String): _on_veh_pressed(id)).bind(v_id))
		_veh_grid.add_child(btn)
		_veh_buttons[v_id] = btn

	_stats_lbl = Label.new()
	_stats_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_stats_lbl.add_theme_font_size_override("font_size", 14)
	_stats_lbl.add_theme_color_override("font_color", Color(0.86, 0.90, 0.94))
	rv.add_child(_stats_lbl)

	var mg_row := HBoxContainer.new()
	mg_row.add_theme_constant_override("separation", 8)
	rv.add_child(mg_row)

	_garage_btn = Button.new()
	_garage_btn.text = "ГАРАЖ"
	_garage_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_garage_btn.custom_minimum_size = Vector2(0, 48)
	UiThemeHelper.style_button(_garage_btn, Color(0.16, 0.24, 0.34), Color(0.55, 0.74, 0.96), 15)
	_garage_btn.pressed.connect(func(): open_garage.emit())
	mg_row.add_child(_garage_btn)

	_base_btn = Button.new()
	_base_btn.text = "БАЗА"
	_base_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_base_btn.custom_minimum_size = Vector2(0, 48)
	UiThemeHelper.style_button(_base_btn, Color(0.16, 0.32, 0.20), Color(0.50, 0.88, 0.54), 15)
	_base_btn.pressed.connect(func(): open_base.emit())
	mg_row.add_child(_base_btn)

	_missions_btn = Button.new()
	_missions_btn.text = "ЗАГРУЗИТЬ"
	_missions_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_missions_btn.custom_minimum_size = Vector2(0, 48)
	UiThemeHelper.style_button(_missions_btn, Color(0.32, 0.24, 0.12), Color(0.95, 0.72, 0.28), 15)
	_missions_btn.pressed.connect(func(): open_missions.emit())
	mg_row.add_child(_missions_btn)

	_play_btn = Button.new()
	_play_btn.text = "НОВАЯ ИГРА"
	_play_btn.custom_minimum_size = Vector2(0, 56)
	UiThemeHelper.style_button(_play_btn, Color(0.82, 0.39, 0.08), Color(1.0, 0.76, 0.26), 20)
	_play_btn.pressed.connect(func(): start_campaign.emit(_selected_vehicle))
	rv.add_child(_play_btn)

	var prog := get_node_or_null("/root/ProgressionManager")
	if prog != null and prog.has_signal("progression_changed") and not prog.is_connected("progression_changed", refresh_from_progression):
		prog.connect("progression_changed", refresh_from_progression)

	refresh_from_progression()
	_sync_layout()

func _on_veh_pressed(v_id: String) -> void:
	var prog := get_node_or_null("/root/ProgressionManager")
	if prog != null and not bool(prog.is_vehicle_unlocked(v_id)):
		open_garage.emit()
		return
	_selected_vehicle = v_id
	if prog != null:
		prog.select_vehicle(v_id)
	refresh_from_progression()

func refresh_from_progression() -> void:
	var prog := get_node_or_null("/root/ProgressionManager")
	if prog != null:
		_selected_vehicle = String(prog.get_selected_vehicle())
		_wallet_lbl.text = "%d КР | %d ЛОМ" % [int(prog.get_credits()), int(prog.get_scrap())]
	for v_id in UpgradeData.VEHICLE_ORDER:
		if not _veh_buttons.has(v_id):
			continue
		var btn: Button = _veh_buttons[v_id]
		var cfg: Dictionary = UpgradeData.VEHICLES[v_id]
		var unlocked := true
		if prog != null:
			unlocked = bool(prog.is_vehicle_unlocked(v_id))
		var short_name := String(cfg["name"])
		if not unlocked:
			short_name += " 🔒"
		btn.text = short_name
		if v_id == _selected_vehicle:
			UiThemeHelper.style_button(btn, Color(0.24, 0.42, 0.20), Color(0.95, 0.65, 0.20), 13)
		elif unlocked:
			UiThemeHelper.style_button(btn, Color(0.11, 0.14, 0.17), Color(0.35, 0.42, 0.50), 13)
		else:
			UiThemeHelper.style_button(btn, Color(0.10, 0.09, 0.11), Color(0.42, 0.32, 0.26), 13)
	_update_stats_text()

func _update_stats_text() -> void:
	var prog := get_node_or_null("/root/ProgressionManager")
	var spec: Dictionary = prog.get_modified_vehicle_spec(_selected_vehicle) if (prog != null and prog.has_method("get_modified_vehicle_spec")) else VehicleData.get_spec(_selected_vehicle)
	var cfg: Dictionary = UpgradeData.VEHICLES.get(_selected_vehicle, UpgradeData.VEHICLES["btr80a"])
	_stats_lbl.text = "• %s\n• HP: %d | Броня: %d%% | Макс. скорость: %.1f м/с\n• Орудие: %d ур. (%d сн.) | Таран: ×%.2f" % [
		String(cfg["role"]),
		int(spec["max_hp"]),
		int(round(float(spec["armor"]) * 100.0)),
		float(spec["max_fwd"]),
		int(spec["shell_dmg"]),
		int(spec["max_ammo"]),
		float(spec["ram_power"]),
	]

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
	if _right_card != null:
		_right_card.custom_minimum_size.x = minf(440.0, maxf(300.0, s.x * 0.42))
