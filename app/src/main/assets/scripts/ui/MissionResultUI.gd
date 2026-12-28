extends Control
class_name MissionResultUI

signal garage_requested()
signal retry_requested()
signal next_mission_requested(next_id: String)
signal menu_requested()

var _card: PanelContainer
var _title_lbl: Label
var _sub_lbl: Label
var _rank_lbl: Label
var _stats_lbl: Label
var _rewards_lbl: Label
var _next_btn: Button
var _next_mission_id: String = ""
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
	bg.color = Color(0.02, 0.025, 0.035, 0.86)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	_card = PanelContainer.new()
	_card.custom_minimum_size = Vector2(560, 0)
	_card.add_theme_stylebox_override("panel", UiThemeHelper.make_panel_style(Color(0.055, 0.07, 0.09, 0.97), Color(0.95, 0.62, 0.18, 0.88), 14, 2))
	center.add_child(_card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	_card.add_child(vb)

	var top_hb := HBoxContainer.new()
	top_hb.add_theme_constant_override("separation", 12)
	vb.add_child(top_hb)

	var title_vb := VBoxContainer.new()
	title_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_vb.add_theme_constant_override("separation", 2)
	top_hb.add_child(title_vb)

	_title_lbl = Label.new()
	_title_lbl.add_theme_font_size_override("font_size", 24)
	_title_lbl.add_theme_color_override("font_color", Color(1.0, 0.78, 0.30))
	title_vb.add_child(_title_lbl)

	_sub_lbl = Label.new()
	_sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sub_lbl.add_theme_font_size_override("font_size", 14)
	_sub_lbl.add_theme_color_override("font_color", Color(0.80, 0.86, 0.92))
	title_vb.add_child(_sub_lbl)

	_rank_lbl = Label.new()
	_rank_lbl.text = "S"
	_rank_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rank_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_rank_lbl.custom_minimum_size = Vector2(72, 72)
	_rank_lbl.add_theme_font_size_override("font_size", 42)
	_rank_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.25))
	top_hb.add_child(_rank_lbl)

	_stats_lbl = Label.new()
	_stats_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_stats_lbl.add_theme_font_size_override("font_size", 15)
	_stats_lbl.add_theme_color_override("font_color", Color(0.92, 0.94, 0.96))
	vb.add_child(_stats_lbl)

	_rewards_lbl = Label.new()
	_rewards_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_rewards_lbl.add_theme_font_size_override("font_size", 16)
	_rewards_lbl.add_theme_color_override("font_color", Color(0.55, 0.94, 0.60))
	vb.add_child(_rewards_lbl)

	var btn_grid := GridContainer.new()
	btn_grid.columns = 2
	btn_grid.add_theme_constant_override("h_separation", 8)
	btn_grid.add_theme_constant_override("v_separation", 8)
	vb.add_child(btn_grid)

	_next_btn = Button.new()
	_next_btn.text = "ДАЛЕЕ"
	_next_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_next_btn.custom_minimum_size = Vector2(0, 50)
	UiThemeHelper.style_button(_next_btn, Color(0.18, 0.50, 0.24), Color(0.50, 0.95, 0.58), 16)
	_next_btn.pressed.connect(func():
		visible = false
		if not _next_mission_id.is_empty():
			next_mission_requested.emit(_next_mission_id)
	)
	btn_grid.add_child(_next_btn)

	var retry_btn := Button.new()
	retry_btn.text = "ПОВТОРИТЬ"
	retry_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	retry_btn.custom_minimum_size = Vector2(0, 50)
	UiThemeHelper.style_button(retry_btn, Color(0.76, 0.38, 0.08), Color(1.0, 0.72, 0.24), 16)
	retry_btn.pressed.connect(func():
		visible = false
		retry_requested.emit()
	)
	btn_grid.add_child(retry_btn)

	var garage_btn := Button.new()
	garage_btn.text = "В ГАРАЖ"
	garage_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	garage_btn.custom_minimum_size = Vector2(0, 50)
	UiThemeHelper.style_button(garage_btn, Color(0.16, 0.24, 0.34), Color(0.55, 0.74, 0.96), 16)
	garage_btn.pressed.connect(func():
		visible = false
		garage_requested.emit()
	)
	btn_grid.add_child(garage_btn)

	var menu_btn := Button.new()
	menu_btn.text = "В МЕНЮ"
	menu_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu_btn.custom_minimum_size = Vector2(0, 50)
	UiThemeHelper.style_button(menu_btn, Color(0.42, 0.16, 0.14), Color(0.92, 0.45, 0.40), 16)
	menu_btn.pressed.connect(func():
		visible = false
		menu_requested.emit()
	)
	btn_grid.add_child(menu_btn)

	_sync_layout()

func show_result(victory: bool, mission_title: String, rank: String, elapsed_sec: float, kills: int, rams: int, hp_pct: int, saved_count: int, reward_c: int, reward_s: int, reward_x: int, next_id: String, failure_reason: String = "") -> void:
	_next_mission_id = next_id if victory else ""
	_title_lbl.text = "МИССИЯ ВЫПОЛНЕНА" if victory else ("МИССИЯ ПРОВАЛЕНА" if not failure_reason.is_empty() else "ЭКИПАЖ ПОГИБ")
	_title_lbl.add_theme_color_override("font_color", Color(0.55, 0.95, 0.56) if victory else Color(0.98, 0.38, 0.34))
	_sub_lbl.text = mission_title if failure_reason.is_empty() else mission_title + "\n" + failure_reason
	_rank_lbl.visible = victory
	_rank_lbl.text = rank
	var rank_col := Color(1.0, 0.86, 0.25) if rank == "S" else (Color(0.50, 0.92, 0.58) if rank == "A" else (Color(0.60, 0.80, 1.0) if rank == "B" else Color(0.82, 0.82, 0.82)))
	_rank_lbl.add_theme_color_override("font_color", rank_col)

	var mins := int(elapsed_sec) / 60
	var secs := int(elapsed_sec) % 60
	_stats_lbl.text = "• Время: %02d:%02d   • Броня: %d%%\n• Уничтожено зомби: %d   • Тараны: %d\n• Спасённых гражданских / персонала: %d" % [
		mins, secs, hp_pct, kills, rams, saved_count
	]
	if victory:
		_rewards_lbl.text = "Награда: +%d КР  •  +%d ЛОМ  •  +%d XP" % [reward_c, reward_s, reward_x]
		_rewards_lbl.visible = true
	else:
		_rewards_lbl.visible = false

	_next_btn.visible = victory and not _next_mission_id.is_empty()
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
	if _card != null:
		_card.custom_minimum_size.x = minf(580.0, maxf(320.0, s.x - 36.0))
