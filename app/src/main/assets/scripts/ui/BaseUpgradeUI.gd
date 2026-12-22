extends Control
class_name BaseUpgradeUI

signal closed()
signal base_upgraded(base_id: String, new_level: int)
signal purchase_sfx(ok: bool)

var _card: PanelContainer
var _scroll: ScrollContainer
var _wallet_lbl: Label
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
	_card.custom_minimum_size = Vector2(680, 0)
	_card.add_theme_stylebox_override("panel", UiThemeHelper.make_panel_style(Color(0.055, 0.07, 0.09, 0.97), Color(0.45, 0.82, 0.42, 0.85), 14, 2))
	center.add_child(_card)

	var root_vb := VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 10)
	_card.add_child(root_vb)

	var hdr_row := HBoxContainer.new()
	hdr_row.add_theme_constant_override("separation", 10)
	root_vb.add_child(hdr_row)

	var title := Label.new()
	title.text = "РАЗВИТИЕ ВОЕННОЙ БАЗЫ"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color(0.55, 0.92, 0.52))
	hdr_row.add_child(title)

	_wallet_lbl = Label.new()
	_wallet_lbl.text = "0 КР | 0 ЛОМ"
	_wallet_lbl.add_theme_font_size_override("font_size", 15)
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

	var hint := Label.new()
	hint.text = "Постройки появляются прямо на территории базы. Площадка ремонта и пополнения БК находится у КПП №1 (зелёный крест)."
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 13)
	hint.add_theme_color_override("font_color", Color(0.76, 0.84, 0.80))
	root_vb.add_child(hint)

	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.custom_minimum_size = Vector2(0, 320)
	root_vb.add_child(_scroll)

	_list_vb = VBoxContainer.new()
	_list_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_vb.add_theme_constant_override("separation", 10)
	_scroll.add_child(_list_vb)

	var prog := get_node_or_null("/root/ProgressionManager")
	if prog != null and prog.has_signal("progression_changed") and not prog.is_connected("progression_changed", refresh):
		prog.connect("progression_changed", refresh)

	_sync_layout()

func open() -> void:
	visible = true
	refresh()
	_sync_layout()

func refresh() -> void:
	var prog := get_node_or_null("/root/ProgressionManager")
	if prog == null:
		return
	var credits := int(prog.get_credits())
	var scrap := int(prog.get_scrap())
	_wallet_lbl.text = "%d КР  |  %d ЛОМ" % [credits, scrap]

	for ch in _list_vb.get_children():
		ch.queue_free()

	for base_id in UpgradeData.BASE_UPGRADE_ORDER:
		var cfg: Dictionary = UpgradeData.BASE_UPGRADES[base_id]
		var lv := int(prog.get_base_level(base_id))
		var max_lv := int(cfg["max_level"])
		var cost := UpgradeData.get_base_upgrade_cost(base_id, lv)
		var maxed := bool(cost["maxed"])
		var cc := int(cost["credits"])
		var cs := int(cost["scrap"])
		var affordable := (not maxed) and credits >= cc and scrap >= cs

		var row_panel := PanelContainer.new()
		row_panel.add_theme_stylebox_override("panel", UiThemeHelper.make_panel_style(Color(0.08, 0.11, 0.10, 0.95), Color(0.32, 0.56, 0.34, 0.7), 10, 1))
		_list_vb.add_child(row_panel)

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 12)
		row_panel.add_child(hb)

		var text_vb := VBoxContainer.new()
		text_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text_vb.add_theme_constant_override("separation", 4)
		hb.add_child(text_vb)

		var name_lbl := Label.new()
		name_lbl.text = "%s   [Ур. %d / %d]" % [String(cfg["name"]), lv, max_lv]
		name_lbl.add_theme_font_size_override("font_size", 16)
		name_lbl.add_theme_color_override("font_color", Color(0.92, 0.98, 0.90))
		text_vb.add_child(name_lbl)

		var desc_lbl := Label.new()
		desc_lbl.text = String(cfg["desc"])
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.add_theme_font_size_override("font_size", 13)
		desc_lbl.add_theme_color_override("font_color", Color(0.74, 0.84, 0.78))
		text_vb.add_child(desc_lbl)

		var pb := ProgressBar.new()
		pb.min_value = 0.0
		pb.max_value = float(max_lv)
		pb.value = float(lv)
		pb.show_percentage = false
		pb.custom_minimum_size = Vector2(0, 10)
		text_vb.add_child(pb)

		var buy_btn := Button.new()
		buy_btn.custom_minimum_size = Vector2(185, 50)
		if maxed:
			buy_btn.text = "ПОСТРОЕНО"
			buy_btn.disabled = true
			UiThemeHelper.style_button(buy_btn, Color(0.16, 0.34, 0.18), Color(0.45, 0.82, 0.48), 14)
		else:
			buy_btn.text = "УЛУЧШИТЬ\n%d КР / %d ЛОМ" % [cc, cs]
			buy_btn.disabled = not affordable
			UiThemeHelper.style_button(buy_btn, Color(0.18, 0.48, 0.24) if affordable else Color(0.12, 0.14, 0.14), Color(0.50, 0.94, 0.56) if affordable else Color(0.36, 0.40, 0.38), 12)
			buy_btn.pressed.connect((func(bid: String):
				var ok := bool(prog.buy_base_upgrade(bid))
				purchase_sfx.emit(ok)
				if ok:
					base_upgraded.emit(bid, int(prog.get_base_level(bid)))
					refresh()
			).bind(base_id))
		hb.add_child(buy_btn)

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
		_card.custom_minimum_size.x = minf(700.0, maxf(320.0, s.x - 36.0))
	if _scroll != null:
		_scroll.custom_minimum_size.y = clampf(s.y - 210.0, 200.0, 480.0)
