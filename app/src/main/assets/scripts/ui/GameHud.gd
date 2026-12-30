extends CanvasLayer
class_name GameHud

signal toggle_sound_pressed()
signal pause_pressed()
signal repair_pressed()
signal disembark_pressed()
signal airstrike_pressed()
signal artillery_pressed()
signal tigr_support_pressed()
signal zoom_delta_pressed(delta: float)

var _root: Control
var _top_bar: HBoxContainer
var _tac_box: HBoxContainer
var _last_vp: Vector2 = Vector2.ZERO
var _hp_bar: ProgressBar
var _vehicle_title_lbl: Label
var _hp_lbl: Label
var _stats_lbl: Label
var _obj_lbl: Label
var _ammo_lbl: Label
var _banner_panel: PanelContainer
var _banner_lbl: Label
var _banner_timer: float = 0.0

var _btn_repair: Button
var _btn_inf: Button
var _btn_air: Button
var _btn_tigr: Button
var _btn_sound: Button
var _zoom_lbl: Label
var _minimap: MinimapWidget
var _obj_arrow: ObjectiveArrow
var _rep_cd_bar: ProgressBar
var _air_cd_bar: ProgressBar

func _ready() -> void:
	# Above the RESTAND grade layer (5): the pixelation/grade overlay must
	# only affect the 3D world, never the HUD. Was 5, same as the grade,
	# and the grade rect is added later, so it pixelated the whole HUD.
	layer = 12
	_root = Control.new()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = UiThemeHelper.get_theme()
	add_child(_root)
	var root := _root

	var vp := get_viewport()
	if vp != null and not vp.size_changed.is_connected(_sync_layout):
		vp.size_changed.connect(_sync_layout)

	# Top bar laid out explicitly from viewport size + safe area insets
	_top_bar = HBoxContainer.new()
	_top_bar.add_theme_constant_override("separation", 12)
	_top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_top_bar)
	var top_bar := _top_bar

	# Top-left status card
	var left_card := PanelContainer.new()
	left_card.custom_minimum_size = Vector2(315, 0)
	top_bar.add_child(left_card)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 4)
	left_card.add_child(lv)

	var hp_row := HBoxContainer.new()
	lv.add_child(hp_row)
	_vehicle_title_lbl = Label.new()
	var title_v := _vehicle_title_lbl
	title_v.text = "БРОНЯ БТР-80А"
	title_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_v.add_theme_font_size_override("font_size", 13)
	title_v.add_theme_color_override("font_color", Color(0.75, 0.80, 0.86))
	hp_row.add_child(title_v)
	_hp_lbl = Label.new()
	_hp_lbl.text = "135/135"
	_hp_lbl.add_theme_font_size_override("font_size", 14)
	_hp_lbl.add_theme_color_override("font_color", Color(0.45, 0.96, 0.52))
	hp_row.add_child(_hp_lbl)

	_hp_bar = ProgressBar.new()
	_hp_bar.min_value = 0
	_hp_bar.max_value = 135
	_hp_bar.value = 135
	_hp_bar.show_percentage = false
	_hp_bar.custom_minimum_size = Vector2(0, 10)
	lv.add_child(_hp_bar)

	_stats_lbl = Label.new()
	_stats_lbl.text = "СКР 0   ПЕХОТА 6/6   ЗОМБИ 0   УБИТО 0"
	_stats_lbl.add_theme_font_size_override("font_size", 13)
	lv.add_child(_stats_lbl)

	# Center objective card
	var mid_card := PanelContainer.new()
	mid_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(mid_card)
	var mv := VBoxContainer.new()
	mv.add_theme_constant_override("separation", 4)
	mid_card.add_child(mv)
	_obj_lbl = Label.new()
	_obj_lbl.text = "МИССИЯ: Выезд с базы"
	_obj_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_obj_lbl.add_theme_font_size_override("font_size", 15)
	_obj_lbl.add_theme_color_override("font_color", Color(1.0, 0.72, 0.24))
	mv.add_child(_obj_lbl)
	_ammo_lbl = Label.new()
	_ammo_lbl.text = "30-мм пушка 2А72: 60/60"
	_ammo_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ammo_lbl.add_theme_font_size_override("font_size", 14)
	mv.add_child(_ammo_lbl)

	# Top-right utility buttons
	var right_box := HBoxContainer.new()
	right_box.add_theme_constant_override("separation", 6)
	top_bar.add_child(right_box)

	var zoom_card := PanelContainer.new()
	right_box.add_child(zoom_card)
	var zh := HBoxContainer.new()
	zh.add_theme_constant_override("separation", 4)
	zoom_card.add_child(zh)
	_zoom_lbl = Label.new()
	_zoom_lbl.text = "34"
	_zoom_lbl.custom_minimum_size = Vector2(26, 0)
	_zoom_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	zh.add_child(_zoom_lbl)
	var zm_btn := Button.new(); zm_btn.text = "-"; zm_btn.custom_minimum_size = Vector2(48, 48)
	zm_btn.pressed.connect(func(): zoom_delta_pressed.emit(4.0))
	zh.add_child(zm_btn)
	var zp_btn := Button.new(); zp_btn.text = "+"; zp_btn.custom_minimum_size = Vector2(48, 48)
	zp_btn.pressed.connect(func(): zoom_delta_pressed.emit(-4.0))
	zh.add_child(zp_btn)

	_btn_sound = Button.new()
	_btn_sound.text = "ЗВУК"
	_btn_sound.custom_minimum_size = Vector2(68, 48)
	_btn_sound.pressed.connect(func(): toggle_sound_pressed.emit())
	right_box.add_child(_btn_sound)

	var btn_pause := Button.new()
	btn_pause.text = "ПАУЗА"
	btn_pause.custom_minimum_size = Vector2(78, 48)
	btn_pause.pressed.connect(func(): pause_pressed.emit())
	right_box.add_child(btn_pause)

	# Top-left tactical buttons positioned neatly below the status card
	_tac_box = HBoxContainer.new()
	_tac_box.add_theme_constant_override("separation", 8)
	_tac_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_tac_box)
	var tac_box := _tac_box

	_btn_repair = Button.new(); _btn_repair.text = "РЕМКОМПЛ."; _btn_repair.custom_minimum_size = Vector2(116, 48)
	_btn_repair.pressed.connect(func(): repair_pressed.emit())
	tac_box.add_child(_btn_repair)
	_rep_cd_bar = ProgressBar.new()
	_rep_cd_bar.min_value = 0.0; _rep_cd_bar.max_value = 18.0; _rep_cd_bar.value = 0.0
	_rep_cd_bar.show_percentage = false
	_rep_cd_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rep_cd_bar.anchor_left = 0.0; _rep_cd_bar.anchor_right = 1.0
	_rep_cd_bar.anchor_top = 1.0; _rep_cd_bar.anchor_bottom = 1.0
	_rep_cd_bar.offset_top = -5.0; _rep_cd_bar.offset_bottom = 0.0
	_btn_repair.add_child(_rep_cd_bar)

	_btn_inf = Button.new(); _btn_inf.text = "ВЫСАДИТЬ"; _btn_inf.custom_minimum_size = Vector2(112, 48)
	_btn_inf.pressed.connect(func(): disembark_pressed.emit())
	tac_box.add_child(_btn_inf)

	_btn_air = Button.new(); _btn_air.text = "МИ-24"; _btn_air.custom_minimum_size = Vector2(92, 48)
	_btn_air.pressed.connect(func(): airstrike_pressed.emit())
	tac_box.add_child(_btn_air)
	var btn_arty := Button.new(); btn_arty.text = "АРТА"; btn_arty.custom_minimum_size = Vector2(92, 48)
	btn_arty.pressed.connect(func(): artillery_pressed.emit())
	tac_box.add_child(btn_arty)
	_air_cd_bar = ProgressBar.new()
	_air_cd_bar.min_value = 0.0; _air_cd_bar.max_value = 30.0; _air_cd_bar.value = 0.0
	_air_cd_bar.show_percentage = false
	_air_cd_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_air_cd_bar.anchor_left = 0.0; _air_cd_bar.anchor_right = 1.0
	_air_cd_bar.anchor_top = 1.0; _air_cd_bar.anchor_bottom = 1.0
	_air_cd_bar.offset_top = -5.0; _air_cd_bar.offset_bottom = 0.0
	_btn_air.add_child(_air_cd_bar)

	_btn_tigr = Button.new(); _btn_tigr.text = "ТИГР"; _btn_tigr.custom_minimum_size = Vector2(92, 48)
	_btn_tigr.visible = false
	UiThemeHelper.style_button(_btn_tigr, Color(0.24, 0.44, 0.18), Color(0.68, 0.94, 0.44), 14)
	_btn_tigr.pressed.connect(func(): tigr_support_pressed.emit())
	tac_box.add_child(_btn_tigr)

	_minimap = MinimapWidget.new()
	root.add_child(_minimap)

	_obj_arrow = ObjectiveArrow.new()
	root.add_child(_obj_arrow)

	# Toast banner placed below tactical buttons to avoid overlap
	_banner_panel = PanelContainer.new()
	_banner_panel.visible = false
	_banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_panel.add_theme_stylebox_override("panel", UiThemeHelper.make_panel_style(Color(0.24, 0.10, 0.04, 0.92), Color(1.0, 0.62, 0.16, 0.95), 10, 2))
	root.add_child(_banner_panel)

	_banner_lbl = Label.new()
	_banner_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_banner_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_lbl.add_theme_font_size_override("font_size", 16)
	_banner_lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.65))
	_banner_panel.add_child(_banner_lbl)

	_sync_layout()

func _get_vp_size() -> Vector2:
	var vp := get_viewport()
	if vp != null:
		var s := vp.get_visible_rect().size
		if s.x > 64.0 and s.y > 64.0:
			return s
	return Vector2(1280.0, 720.0)

func _get_safe_insets(vp: Vector2) -> Dictionary:
	var left_pad := 18.0
	var right_pad := 18.0
	var top_pad := 14.0
	var win_sz := DisplayServer.window_get_size()
	if win_sz.x > 0 and win_sz.y > 0:
		var safe := DisplayServer.get_display_safe_area()
		if safe.size.x > 0 and safe.size.y > 0:
			var sx := vp.x / float(win_sz.x)
			var sy := vp.y / float(win_sz.y)
			left_pad = maxf(left_pad, float(safe.position.x) * sx + 10.0)
			right_pad = maxf(right_pad, float(maxi(0, win_sz.x - safe.end.x)) * sx + 10.0)
			top_pad = maxf(top_pad, float(safe.position.y) * sy + 8.0)
	return {"left": clampf(left_pad, 14.0, 110.0), "right": clampf(right_pad, 14.0, 110.0), "top": clampf(top_pad, 12.0, 72.0)}

func _sync_layout() -> void:
	if _root == null:
		return
	var vp := _get_vp_size()
	_last_vp = vp

	_root.anchor_left = 0.0
	_root.anchor_top = 0.0
	_root.anchor_right = 0.0
	_root.anchor_bottom = 0.0
	_root.position = Vector2.ZERO
	_root.size = vp

	var insets := _get_safe_insets(vp)
	var safe_l: float = insets["left"]
	var safe_r: float = insets["right"]
	var safe_t: float = insets["top"]
	var usable_w := maxf(640.0, vp.x - safe_l - safe_r)

	_top_bar.position = Vector2(safe_l, safe_t)
	_top_bar.size = Vector2(usable_w, 84.0)

	_tac_box.position = Vector2(safe_l, safe_t + 94.0)
	_tac_box.size = Vector2(minf(520.0, usable_w), 50.0)

	if _minimap != null:
		var is_narrow := vp.x < 1050.0
		var mw := 124.0 if is_narrow else 164.0
		var mh := 92.0 if is_narrow else 116.0
		_minimap.position = Vector2(vp.x - safe_r - mw, safe_t + 94.0)
		_minimap.size = Vector2(mw, mh)

	if _obj_arrow != null:
		_obj_arrow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var banner_w := minf(usable_w - 36.0, 920.0)
	var banner_x := safe_l + (usable_w - banner_w) * 0.5
	_banner_panel.position = Vector2(banner_x, safe_t + 154.0)
	_banner_panel.size = Vector2(banner_w, 54.0)

func show_banner(msg: String, dur: float = 4.2) -> void:
	_banner_lbl.text = msg
	_banner_panel.visible = true
	_banner_timer = dur

func _process(dt: float) -> void:
	var vp := _get_vp_size()
	if vp != _last_vp:
		_sync_layout()
	if _banner_timer > 0.0:
		_banner_timer -= dt
		if _banner_timer <= 0.0:
			_banner_panel.visible = false

func update_hud(player: Node, zombie_sys: Node, infantry: Node, heli: Node, tigr_sup: Node, zoom_d: float, muted: bool) -> void:
	if player != null:
		_hp_bar.max_value = float(player.max_hp)
		_hp_bar.value = float(player.hp)
		_hp_lbl.text = "%d/%d" % [int(player.hp), int(player.max_hp)]
		var spd_kmh := int(absf(float(player.speed)) * 3.6)
		var inf_n := int(infantry.alive_count) if infantry != null else 0
		var z_n := int(zombie_sys.active_count) if zombie_sys != null else 0
		var k_n := int(zombie_sys.kill_count) if zombie_sys != null else 0
		_stats_lbl.text = "СКР %d   ПЕХОТА %d/6   ЗОМБИ %d   УБИТО %d" % [spd_kmh, inf_n, z_n, k_n]
		var cur_ammo := int(player.ammo)
		var mx_ammo := int(player.max_ammo)
		var weapon_name := String(player.spec.get("weapon_name", "30-мм пушка 2А72"))
		if _vehicle_title_lbl != null:
			_vehicle_title_lbl.text = "БРОНЯ " + String(player.spec.get("name", "БТР-80А"))
		if cur_ammo <= 0:
			_ammo_lbl.text = "%s: 0/%d — ИЩИ ЗЕЛЁНЫЕ ЯЩИКИ!" % [weapon_name, mx_ammo]
			_ammo_lbl.add_theme_color_override("font_color", Color(1.0, 0.30, 0.24))
		elif cur_ammo <= 10:
			_ammo_lbl.text = "%s: %d/%d (МАЛО!)" % [weapon_name, cur_ammo, mx_ammo]
			_ammo_lbl.add_theme_color_override("font_color", Color(1.0, 0.72, 0.22))
		else:
			_ammo_lbl.text = "%s: %d/%d" % [weapon_name, cur_ammo, mx_ammo]
			_ammo_lbl.add_theme_color_override("font_color", Color(0.92, 0.96, 0.99))
		var rep_cd := float(player.repair_cooldown)
		_btn_repair.text = ("РЕМ %.0fс" % rep_cd) if rep_cd > 0.0 else "РЕМКОМПЛ."
		if _rep_cd_bar != null:
			_rep_cd_bar.value = clampf(rep_cd, 0.0, 18.0)

	if infantry != null:
		_btn_inf.text = "НА БОРТ" if bool(infantry.disembarked) else "ВЫСАДИТЬ"
	if heli != null:
		_btn_air.text = "МИ-24 В БОЮ" if bool(heli.active) else "МИ-24"
		if _air_cd_bar != null:
			var air_cd := float(heli.cooldown) if ("cooldown" in heli) else 0.0
			_air_cd_bar.value = clampf(air_cd, 0.0, 30.0)
	if tigr_sup != null and infantry != null:
		var need_tigr := (int(infantry.alive_count) <= 2 or not bool(infantry.disembarked) and int(infantry.alive_count) == 0)
		_btn_tigr.visible = need_tigr and String(tigr_sup.state) == "hidden"

	_zoom_lbl.text = str(int(round(zoom_d)))
	_btn_sound.text = "ТИХО" if muted else "ЗВУК"

func update_tactical_overlay(
	cam: Camera3D,
	player: Node,
	zombie_sys: Node,
	infantry: Node,
	tigr_sup: Node,
	cmd_tigr: Node,
	world_physics: Node,
	obj_pos: Vector3,
	has_obj: bool
) -> void:
	if _minimap != null:
		_minimap.update_data(player, zombie_sys, infantry, tigr_sup, cmd_tigr, world_physics, obj_pos, has_obj)
	if _obj_arrow != null and player != null:
		_obj_arrow.update_target(cam, player.position, obj_pos, has_obj)

func set_objective(txt: String) -> void:
	if _obj_lbl != null:
		_obj_lbl.text = txt
