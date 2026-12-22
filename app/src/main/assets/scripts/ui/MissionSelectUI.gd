extends Control
class_name MissionSelectUI

signal closed()
signal mission_selected(mission_id: String)
signal ui_click()

var _card: PanelContainer
var _scroll: ScrollContainer
var _list_vb: VBoxContainer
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
	_card.custom_minimum_size = Vector2(700, 0)
	_card.add_theme_stylebox_override("panel", UiThemeHelper.make_panel_style(Color(0.055, 0.07, 0.09, 0.97), Color(0.95, 0.60, 0.16, 0.85), 14, 2))
	center.add_child(_card)

	var root_vb := VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 10)
	_card.add_child(root_vb)

	var hdr_row := HBoxContainer.new()
	hdr_row.add_theme_constant_override("separation", 10)
	root_vb.add_child(hdr_row)

	var title := Label.new()
	title.text = "ОПЕРАЦИИ КАМПАНИИ (5 МИССИЙ)"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color(1.0, 0.74, 0.28))
	hdr_row.add_child(title)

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
	_scroll.custom_minimum_size = Vector2(0, 360)
	root_vb.add_child(_scroll)

	_list_vb = VBoxContainer.new()
	_list_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_vb.add_theme_constant_override("separation", 9)
	_scroll.add_child(_list_vb)

	_sync_layout()

func open() -> void:
	visible = true
	refresh()
	_sync_layout()

func refresh() -> void:
	for ch in _list_vb.get_children():
		ch.queue_free()

	var prog := get_node_or_null("/root/ProgressionManager")
	for mid in MissionData.MISSION_ORDER:
		var m := MissionData.get_mission(mid)
		var unlocked := (mid == "base_breakout")
		var rank := ""
		if prog != null and prog.has_method("is_mission_unlocked"):
			unlocked = bool(prog.is_mission_unlocked(mid))
			rank = String(prog.get_mission_rank(mid))

		var row_panel := PanelContainer.new()
		var border_col := Color(0.95, 0.62, 0.18, 0.75) if unlocked else Color(0.30, 0.34, 0.38, 0.55)
		row_panel.add_theme_stylebox_override("panel", UiThemeHelper.make_panel_style(Color(0.08, 0.10, 0.13, 0.95), border_col, 10, 1))
		_list_vb.add_child(row_panel)

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 12)
		row_panel.add_child(hb)

		var info_vb := VBoxContainer.new()
		info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_vb.add_theme_constant_override("separation", 3)
		hb.add_child(info_vb)

		var hdr_lbl := Label.new()
		var rank_tag := ("   [РАНГ: %s]" % rank) if not rank.is_empty() else ""
		hdr_lbl.text = "%d. %s%s" % [int(m["index"]), String(m["title"]), rank_tag]
		hdr_lbl.add_theme_font_size_override("font_size", 16)
		hdr_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.55) if unlocked else Color(0.55, 0.58, 0.64))
		info_vb.add_child(hdr_lbl)

		var sub_lbl := Label.new()
		sub_lbl.text = "%s — %s" % [String(m["subtitle"]), String(m["desc"])]
		sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sub_lbl.add_theme_font_size_override("font_size", 12)
		sub_lbl.add_theme_color_override("font_color", Color(0.76, 0.82, 0.88))
		info_vb.add_child(sub_lbl)

		var rew_lbl := Label.new()
		rew_lbl.text = "Награда: +%d КР  •  +%d ЛОМ  •  +%d XP" % [int(m["reward_credits"]), int(m["reward_scrap"]), int(m["reward_xp"])]
		rew_lbl.add_theme_font_size_override("font_size", 12)
		rew_lbl.add_theme_color_override("font_color", Color(0.58, 0.88, 0.62))
		info_vb.add_child(rew_lbl)

		var go_btn := Button.new()
		go_btn.custom_minimum_size = Vector2(142, 50)
		if unlocked:
			go_btn.text = "ИГРАТЬ" if rank.is_empty() else "ПОВТОРИТЬ"
			go_btn.disabled = false
			UiThemeHelper.style_button(go_btn, Color(0.80, 0.40, 0.08), Color(1.0, 0.76, 0.26), 14)
			go_btn.pressed.connect((func(id: String):
				ui_click.emit()
				visible = false
				mission_selected.emit(id)
			).bind(mid))
		else:
			go_btn.text = "ЗАКРЫТА"
			go_btn.disabled = true
			UiThemeHelper.style_button(go_btn, Color(0.11, 0.12, 0.14), Color(0.32, 0.34, 0.38), 14)
		hb.add_child(go_btn)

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
		_card.custom_minimum_size.x = minf(740.0, maxf(320.0, s.x - 36.0))
	if _scroll != null:
		_scroll.custom_minimum_size.y = clampf(s.y - 170.0, 220.0, 520.0)
