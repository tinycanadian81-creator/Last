extends Control
class_name GarageUI

signal closed()
signal vehicle_selected(v_id: String)
signal purchase_sfx(ok: bool)

var _card: PanelContainer
var _scroll: ScrollContainer
var _wallet_lbl: Label
var _veh_grid: GridContainer
var _veh_buttons: Dictionary = {}
var _detail_title: Label
var _detail_stats: Label
var _action_btn: Button
var _upgrades_box: VBoxContainer
var _preview_id: String = "btr80a"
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
	bg.color = Color(0.02, 0.025, 0.035, 0.84)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	_card = PanelContainer.new()
	_card.custom_minimum_size = Vector2(720, 0)
	_card.add_theme_stylebox_override("panel", UiThemeHelper.make_panel_style(Color(0.055, 0.07, 0.09, 0.97), Color(0.95, 0.60, 0.16, 0.85), 14, 2))
	center.add_child(_card)

	var root_vb := VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 10)
	_card.add_child(root_vb)

	var hdr_row := HBoxContainer.new()
	hdr_row.add_theme_constant_override("separation", 10)
	root_vb.add_child(hdr_row)

	var title := Label.new()
	title.text = "ГАРАЖ И МОДЕРНИЗАЦИЯ"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color(1.0, 0.72, 0.25))
	hdr_row.add_child(title)

	_wallet_lbl = Label.new()
	_wallet_lbl.text = "0 КР | 0 ЛОМ | 0 XP"
	_wallet_lbl.add_theme_font_size_override("font_size", 15)
	_wallet_lbl.add_theme_color_override("font_color", Color(0.86, 0.92, 0.96))
	hdr_row.add_child(_wallet_lbl)

	var close_btn := Button.new()
	close_btn.text = "ЗАКРЫТЬ"
	close_btn.custom_minimum_size = Vector2(118, 48)
	UiThemeHelper.style_button(close_btn, Color(0.45, 0.16, 0.14), Color(0.95, 0.45, 0.40), 14)
	close_btn.pressed.connect(func():
		visible = false
		closed.emit()
	)
	hdr_row.add_child(close_btn)

	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.custom_minimum_size = Vector2(0, 380)
	root_vb.add_child(_scroll)

	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	_scroll.add_child(body)

	_veh_grid = GridContainer.new()
	_veh_grid.columns = 2
	_veh_grid.add_theme_constant_override("h_separation", 8)
	_veh_grid.add_theme_constant_override("v_separation", 8)
	body.add_child(_veh_grid)

	for v_id in UpgradeData.VEHICLE_ORDER:
		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 52)
		btn.pressed.connect((func(id: String):
			_preview_id = id
			purchase_sfx.emit(true)
			refresh()
		).bind(v_id))
		_veh_grid.add_child(btn)
		_veh_buttons[v_id] = btn

	var info_panel := PanelContainer.new()
	info_panel.add_theme_stylebox_override("panel", UiThemeHelper.make_panel_style(Color(0.08, 0.10, 0.13, 0.96), Color(0.32, 0.42, 0.50, 0.7), 10, 1))
	body.add_child(info_panel)

	var info_vb := VBoxContainer.new()
	info_vb.add_theme_constant_override("separation", 8)
	info_panel.add_child(info_vb)

	_detail_title = Label.new()
	_detail_title.add_theme_font_size_override("font_size", 18)
	_detail_title.add_theme_color_override("font_color", Color(1.0, 0.78, 0.34))
	info_vb.add_child(_detail_title)

	_detail_stats = Label.new()
	_detail_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_stats.add_theme_font_size_override("font_size", 14)
	info_vb.add_child(_detail_stats)

	_action_btn = Button.new()
	_action_btn.custom_minimum_size = Vector2(0, 48)
	_action_btn.pressed.connect(_on_vehicle_action)
	info_vb.add_child(_action_btn)

	var up_hdr := Label.new()
	up_hdr.text = "УЛУЧШЕНИЯ ВЫБРАННОЙ МАШИНЫ"
	up_hdr.add_theme_font_size_override("font_size", 14)
	up_hdr.add_theme_color_override("font_color", Color(1.0, 0.72, 0.25))
	body.add_child(up_hdr)

	_upgrades_box = VBoxContainer.new()
	_upgrades_box.add_theme_constant_override("separation", 8)
	body.add_child(_upgrades_box)

	var prog := get_node_or_null("/root/ProgressionManager")
	if prog != null and prog.has_signal("progression_changed") and not prog.is_connected("progression_changed", refresh):
		prog.connect("progression_changed", refresh)

	_sync_layout()

func open(active_vehicle: String) -> void:
	_preview_id = active_vehicle if UpgradeData.VEHICLES.has(active_vehicle) else "btr80a"
	visible = true
	refresh()
	_sync_layout()

func refresh() -> void:
	var prog := get_node_or_null("/root/ProgressionManager")
	if prog == null:
		return
	var credits := int(prog.get_credits())
	var scrap := int(prog.get_scrap())
	var xp := int(prog.get_xp())
	var selected := String(prog.get_selected_vehicle())
	_wallet_lbl.text = "%d КР  |  %d ЛОМ  |  %d XP" % [credits, scrap, xp]

	for v_id in UpgradeData.VEHICLE_ORDER:
		var btn: Button = _veh_buttons[v_id]
		var cfg: Dictionary = UpgradeData.VEHICLES[v_id]
		var unlocked := bool(prog.is_vehicle_unlocked(v_id))
		var mark := " [АКТИВ.]" if v_id == selected else ("" if unlocked else " [ЗАКР.]")
		btn.text = String(cfg["name"]) + mark
		if v_id == _preview_id:
			UiThemeHelper.style_button(btn, Color(0.24, 0.36, 0.20), Color(1.0, 0.72, 0.24), 14)
		elif unlocked:
			UiThemeHelper.style_button(btn, Color(0.11, 0.145, 0.18), Color(0.42, 0.52, 0.62), 14)
		else:
			UiThemeHelper.style_button(btn, Color(0.10, 0.09, 0.11), Color(0.48, 0.36, 0.28), 14)

	var v_cfg: Dictionary = UpgradeData.VEHICLES[_preview_id]
	var v_unlocked := bool(prog.is_vehicle_unlocked(_preview_id))
	var spec: Dictionary = prog.get_modified_vehicle_spec(_preview_id)
	_detail_title.text = "%s — %s" % [String(v_cfg["name"]), String(v_cfg["role"])]
	_detail_stats.text = "%s\nHP: %d  |  Броня: %d%%  |  Скорость: %.1f м/с  |  Масса: %.1f т\nУрон орудия: %d  |  БК: %d  |  Таран: ×%.2f  |  ПКТ: %.1f" % [
		String(v_cfg["desc"]),
		int(spec["max_hp"]),
		int(round(float(spec["armor"]) * 100.0)),
		float(spec["max_fwd"]),
		float(spec["mass"]),
		int(spec["shell_dmg"]),
		int(spec["max_ammo"]),
		float(spec["ram_power"]),
		float(spec["mg_dmg"]),
	]

	if v_unlocked:
		if _preview_id == selected:
			_action_btn.text = "ВЫБРАНА ДЛЯ ВЫЕЗДА"
			_action_btn.disabled = true
			UiThemeHelper.style_button(_action_btn, Color(0.16, 0.36, 0.20), Color(0.45, 0.85, 0.55), 15)
		else:
			_action_btn.text = "ВЫБРАТЬ ТЕХНИКУ"
			_action_btn.disabled = false
			UiThemeHelper.style_button(_action_btn, Color(0.20, 0.46, 0.24), Color(0.55, 0.95, 0.60), 15)
	else:
		var cc := int(v_cfg["cost_credits"])
		var cs := int(v_cfg["cost_scrap"])
		var can_buy := credits >= cc and scrap >= cs
		_action_btn.text = "РАЗБЛОКИРОВАТЬ: %d КР + %d ЛОМ" % [cc, cs]
		_action_btn.disabled = not can_buy
		UiThemeHelper.style_button(_action_btn, Color(0.76, 0.38, 0.08) if can_buy else Color(0.14, 0.14, 0.16), Color(1.0, 0.72, 0.24) if can_buy else Color(0.35, 0.35, 0.38), 15)

	for ch in _upgrades_box.get_children():
		ch.queue_free()

	for track_id in UpgradeData.VEHICLE_UPGRADE_ORDER:
		var t_cfg: Dictionary = UpgradeData.VEHICLE_UPGRADES[track_id]
		var lv := int(prog.get_vehicle_upgrade_level(_preview_id, track_id))
		var max_lv := int(t_cfg["max_level"])
		var cost := UpgradeData.get_vehicle_upgrade_cost(track_id, lv)
		var maxed := bool(cost["maxed"])
		var cc2 := int(cost["credits"])
		var cs2 := int(cost["scrap"])
		var affordable := v_unlocked and (not maxed) and credits >= cc2 and scrap >= cs2

		var row_panel := PanelContainer.new()
		row_panel.add_theme_stylebox_override("panel", UiThemeHelper.make_panel_style(Color(0.08, 0.10, 0.13, 0.94), Color(0.28, 0.36, 0.44, 0.65), 8, 1))
		_upgrades_box.add_child(row_panel)

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		row_panel.add_child(hb)

		var text_vb := VBoxContainer.new()
		text_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text_vb.add_theme_constant_override("separation", 2)
		hb.add_child(text_vb)

		var name_lbl := Label.new()
		name_lbl.text = "%s   [Ур. %d / %d]" % [String(t_cfg["name"]), lv, max_lv]
		name_lbl.add_theme_font_size_override("font_size", 15)
		name_lbl.add_theme_color_override("font_color", Color(0.96, 0.94, 0.88))
		text_vb.add_child(name_lbl)

		var desc_lbl := Label.new()
		desc_lbl.text = String(t_cfg["desc"])
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.add_theme_font_size_override("font_size", 12)
		desc_lbl.add_theme_color_override("font_color", Color(0.72, 0.78, 0.86))
		text_vb.add_child(desc_lbl)

		var buy_btn := Button.new()
		buy_btn.custom_minimum_size = Vector2(180, 48)
		if maxed:
			buy_btn.text = "МАКСИМУМ"
			buy_btn.disabled = true
			UiThemeHelper.style_button(buy_btn, Color(0.14, 0.28, 0.18), Color(0.42, 0.75, 0.48), 13)
		elif not v_unlocked:
			buy_btn.text = "НУЖНА МАШИНА"
			buy_btn.disabled = true
			UiThemeHelper.style_button(buy_btn, Color(0.10, 0.11, 0.13), Color(0.32, 0.34, 0.38), 13)
		else:
			buy_btn.text = "%d КР / %d ЛОМ" % [cc2, cs2]
			buy_btn.disabled = not affordable
			UiThemeHelper.style_button(buy_btn, Color(0.74, 0.38, 0.08) if affordable else Color(0.12, 0.14, 0.17), Color(1.0, 0.74, 0.24) if affordable else Color(0.36, 0.40, 0.46), 13)
			buy_btn.pressed.connect((func(tid: String):
				var ok := bool(prog.buy_vehicle_upgrade(_preview_id, tid))
				purchase_sfx.emit(ok)
				if ok:
					refresh()
			).bind(track_id))
		hb.add_child(buy_btn)

func _on_vehicle_action() -> void:
	var prog := get_node_or_null("/root/ProgressionManager")
	if prog == null:
		return
	if bool(prog.is_vehicle_unlocked(_preview_id)):
		if bool(prog.select_vehicle(_preview_id)):
			purchase_sfx.emit(true)
			vehicle_selected.emit(_preview_id)
			refresh()
	else:
		var ok := bool(prog.buy_vehicle(_preview_id))
		purchase_sfx.emit(ok)
		if ok:
			vehicle_selected.emit(_preview_id)
			refresh()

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
		_card.custom_minimum_size.x = minf(760.0, maxf(320.0, s.x - 36.0))
	if _scroll != null:
		_scroll.custom_minimum_size.y = clampf(s.y - 165.0, 220.0, 560.0)
	if _veh_grid != null:
		_veh_grid.columns = 4 if s.x >= 960.0 else 2
