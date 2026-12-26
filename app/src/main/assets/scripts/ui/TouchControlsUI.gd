extends Control
class_name TouchControlsUI

signal turret_nudge(delta: float)
signal fire_changed(active: bool)
signal toggle_auto_mg()

var joy_vec: Vector2 = Vector2.ZERO
var drive_throttle: float = 0.0
var drive_steer: float = 0.0
var turret_hold: float = 0.0

var _left_held: bool = false
var _right_held: bool = false
var _gas_held: bool = false
var _rev_held: bool = false

var _left_tid: int = -1
var _right_tid: int = -1
var _gas_tid: int = -1
var _rev_tid: int = -1
var _fire_tid: int = -1
var _aim_tid: int = -1
var _t_left_tid: int = -1
var _t_right_tid: int = -1
var _mouse_aim_active: bool = false
var _mouse_active_btn: String = ""
var _last_vp: Vector2 = Vector2.ZERO

var _btn_left: Button
var _btn_right: Button
var _btn_gas: Button
var _btn_rev: Button
var _btn_fire: Button
var _btn_mg: Button
var _btn_t_left: Button
var _btn_t_right: Button
var _aim_pad: Panel
var _mg_active: bool = true
var _control_scheme: String = "arrows" # "arrows" | "joystick"
var _hud_opacity: float = 0.94
var _haptics_enabled: bool = true
var _joy_tid: int = -1
var _joy_center: Vector2 = Vector2(120.0, 580.0)
var _joy_radius: float = 68.0
var _joy_knob_off: Vector2 = Vector2.ZERO
var _mouse_joy_active: bool = false
var _button_scale: float = 1.0
var _button_mirror: bool = false
func set_button_prefs(scale_v: float, mirrored: bool) -> void:
	_button_scale = clampf(scale_v, 0.75, 1.35)
	_button_mirror = mirrored
	_layout_controls()

func _ready() -> void:
	theme = UiThemeHelper.get_theme()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visibility_changed.connect(_on_vis_changed)

	var vp := get_viewport()
	if vp != null and not vp.size_changed.is_connected(_layout_controls):
		vp.size_changed.connect(_layout_controls)

	# Bottom-left racing steering buttons: ◀ and ▶
	_btn_left = Button.new()
	_btn_left.name = "BtnLeft"
	_btn_left.text = "◀"
	_btn_left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiThemeHelper.style_button(_btn_left, Color(0.06, 0.08, 0.11, 0.55), Color(1.0, 1.0, 1.0, 0.55), 34)
	add_child(_btn_left)

	_btn_right = Button.new()
	_btn_right.name = "BtnRight"
	_btn_right.text = "▶"
	_btn_right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiThemeHelper.style_button(_btn_right, Color(0.06, 0.08, 0.11, 0.55), Color(1.0, 1.0, 1.0, 0.55), 34)
	add_child(_btn_right)

	# Bottom-right racing pedals: ▲ (Gas) and ▼ (Brake/Reverse)
	_btn_gas = Button.new()
	_btn_gas.name = "BtnGas"
	_btn_gas.text = "▲"
	_btn_gas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiThemeHelper.style_button(_btn_gas, Color(0.10, 0.30, 0.16, 0.60), Color(0.65, 1.0, 0.60, 0.70), 32)
	add_child(_btn_gas)

	_btn_rev = Button.new()
	_btn_rev.name = "BtnRev"
	_btn_rev.text = "▼"
	_btn_rev.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiThemeHelper.style_button(_btn_rev, Color(0.30, 0.18, 0.08, 0.60), Color(1.0, 0.78, 0.35, 0.70), 32)
	add_child(_btn_rev)

	# Big RED cannon FIRE button
	_btn_fire = Button.new()
	_btn_fire.name = "BtnFire"
	_btn_fire.text = "ОГОНЬ\n60/60"
	_btn_fire.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fire_st := UiThemeHelper.make_panel_style(Color(0.84, 0.12, 0.10, 0.96), Color(1.0, 0.48, 0.36, 1.0), 58, 4)
	_btn_fire.add_theme_stylebox_override("normal", fire_st)
	_btn_fire.add_theme_stylebox_override("hover", UiThemeHelper.make_panel_style(Color(0.92, 0.18, 0.14, 0.98), Color(1.0, 0.68, 0.46, 1.0), 58, 4))
	_btn_fire.add_theme_stylebox_override("pressed", UiThemeHelper.make_panel_style(Color(0.60, 0.06, 0.05, 0.98), Color(1.0, 0.85, 0.50, 1.0), 58, 4))
	_btn_fire.add_theme_font_size_override("font_size", 18)
	_btn_fire.add_theme_color_override("font_color", Color(1.0, 0.97, 0.95))
	add_child(_btn_fire)

	_btn_mg = Button.new()
	_btn_mg.name = "BtnMg"
	_btn_mg.text = "ПКТ\nАВТО"
	UiThemeHelper.style_button(_btn_mg, Color(0.48, 0.35, 0.10, 0.95), Color(0.98, 0.80, 0.28, 1.0), 13)
	_btn_mg.pressed.connect(func(): toggle_auto_mg.emit())
	add_child(_btn_mg)

	_btn_t_left = Button.new()
	_btn_t_left.name = "BtnTurretL"
	_btn_t_left.text = "↺"
	_btn_t_left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiThemeHelper.style_button(_btn_t_left, Color(0.06, 0.08, 0.11, 0.55), Color(1.0, 1.0, 1.0, 0.50), 22)
	add_child(_btn_t_left)

	_btn_t_right = Button.new()
	_btn_t_right.name = "BtnTurretR"
	_btn_t_right.text = "↻"
	_btn_t_right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiThemeHelper.style_button(_btn_t_right, Color(0.06, 0.08, 0.11, 0.55), Color(1.0, 1.0, 1.0, 0.50), 22)
	add_child(_btn_t_right)

	_aim_pad = Panel.new()
	_aim_pad.name = "AimPad"
	_aim_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_aim_pad.add_theme_stylebox_override(
		"panel",
		UiThemeHelper.make_panel_style(Color(0.05, 0.07, 0.10, 0.72), Color(0.95, 0.38, 0.28, 0.82), 12, 2)
	)
	add_child(_aim_pad)

	var aim_lbl := Label.new()
	aim_lbl.text = "ПРИЦЕЛ ◀ ▶"
	aim_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	aim_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	aim_lbl.add_theme_font_size_override("font_size", 13)
	aim_lbl.add_theme_color_override("font_color", Color(0.96, 0.92, 0.90, 0.92))
	aim_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	aim_lbl.name = "AimLabel"
	_aim_pad.add_child(aim_lbl)

	_layout_controls()

func _process(_delta: float) -> void:
	var vp := _get_vp_size()
	if vp != _last_vp:
		_layout_controls()

func _get_vp_size() -> Vector2:
	var vp := get_viewport()
	if vp != null:
		var s := vp.get_visible_rect().size
		if s.x > 64.0 and s.y > 64.0:
			return s
	return Vector2(1280.0, 720.0)

func _get_safe_insets(vp: Vector2) -> Dictionary:
	var left_pad := 28.0
	var right_pad := 28.0
	var bottom_pad := 28.0
	var win_sz := DisplayServer.window_get_size()
	if win_sz.x > 0 and win_sz.y > 0:
		var safe := DisplayServer.get_display_safe_area()
		if safe.size.x > 0 and safe.size.y > 0:
			var sx := vp.x / float(win_sz.x)
			var sy := vp.y / float(win_sz.y)
			left_pad = maxf(left_pad, float(safe.position.x) * sx + 12.0)
			right_pad = maxf(right_pad, float(maxi(0, win_sz.x - safe.end.x)) * sx + 12.0)
			bottom_pad = maxf(bottom_pad, float(maxi(0, win_sz.y - safe.end.y)) * sy + 14.0)
	return {"left": clampf(left_pad, 20.0, 120.0), "right": clampf(right_pad, 20.0, 120.0), "bottom": clampf(bottom_pad, 20.0, 100.0)}

func _layout_controls() -> void:
	if _btn_left == null:
		return
	var vp := _get_vp_size()
	_last_vp = vp

	anchor_left = 0.0
	anchor_top = 0.0
	anchor_right = 0.0
	anchor_bottom = 0.0
	position = Vector2.ZERO
	size = vp

	var insets := _get_safe_insets(vp)
	var safe_l: float = insets["left"]
	var safe_r: float = insets["right"]
	var safe_b: float = insets["bottom"]

	# Bottom-left: Racing steering arrows ◀  ▶
	var st_w := 88.0 * _button_scale
	var st_h := 88.0 * _button_scale
	var st_y := vp.y - safe_b - st_h
	_btn_left.position = Vector2(safe_l, st_y)
	_btn_left.size = Vector2(st_w, st_h)
	_btn_right.position = Vector2(safe_l + st_w + 14.0, st_y)
	_btn_right.size = Vector2(st_w, st_h)

	# Bottom-left above steering: Turret aim pad + ↺ ↻ buttons for easy thumb reach
	var aim_w := st_w * 2.0 + 14.0
	var aim_h := 48.0
	_aim_pad.position = Vector2(safe_l, st_y - 12.0 - aim_h)
	_aim_pad.size = Vector2(aim_w, aim_h)
	var aim_lbl := _aim_pad.get_node_or_null("AimLabel") as Label
	if aim_lbl != null:
		aim_lbl.position = Vector2.ZERO
		aim_lbl.size = _aim_pad.size

	# Bottom-right: Racing gas ▲ / reverse ▼ arrows (right edge)
	var ped_w := 88.0 * _button_scale
	var ped_h := 82.0 * _button_scale
	var ped_x := vp.x - safe_r - ped_w
	_btn_rev.position = Vector2(ped_x, vp.y - safe_b - ped_h)
	_btn_rev.size = Vector2(ped_w, ped_h)
	_btn_gas.position = Vector2(ped_x, _btn_rev.position.y - 12.0 - ped_h)
	_btn_gas.size = Vector2(ped_w, ped_h)

	# Big RED round cannon fire button right beside the pedals
	var fire_sz := 118.0 * _button_scale
	_btn_fire.position = Vector2(ped_x - 16.0 - fire_sz, vp.y - safe_b - fire_sz - 12.0)
	_btn_fire.size = Vector2(fire_sz, fire_sz)

	# Above fire button: compact ПКТ toggle + turret fine rotate ↺ / ↻
	var aux_y := _btn_fire.position.y - 10.0 - 54.0
	_btn_mg.position = Vector2(_btn_fire.position.x, aux_y)
	_btn_mg.size = Vector2(74.0, 54.0)
	var t_sz := 54.0 * _button_scale
	_btn_t_left.position = Vector2(_btn_fire.position.x - 12.0 - t_sz * 2.0 - 8.0, vp.y - safe_b - t_sz - 12.0)
	_btn_t_left.size = Vector2(t_sz, t_sz)
	_btn_t_right.position = Vector2(_btn_t_left.position.x + t_sz + 8.0, vp.y - safe_b - t_sz - 12.0)
	_btn_t_right.size = Vector2(t_sz, t_sz)

	# Prevent overlap on narrow portrait cover screen (904px wide)
	if _btn_t_left.position.x < _btn_right.position.x + _btn_right.size.x + 12.0:
		_btn_t_left.position = Vector2(safe_l, _aim_pad.position.y - 10.0 - t_sz)
		_btn_t_right.position = Vector2(safe_l + t_sz + 8.0, _aim_pad.position.y - 10.0 - t_sz)

	if _button_mirror:
		for b in [_btn_left, _btn_right, _btn_gas, _btn_rev, _btn_fire, _btn_mg, _btn_t_left, _btn_t_right, _aim_pad]:
			b.position.x = vp.x - b.position.x - b.size.x
	_joy_radius = (66.0 if vp.x < 1050.0 else 76.0) * _button_scale
	_joy_center = Vector2((vp.x - safe_r - _joy_radius - 12.0) if _button_mirror else (safe_l + _joy_radius + 12.0), vp.y - safe_b - _joy_radius - 6.0)
	_apply_scheme_visuals()

func set_control_prefs(scheme: String, opacity: float, haptics: bool) -> void:
	_control_scheme = "joystick" if scheme == "joystick" else "arrows"
	_hud_opacity = clampf(opacity, 0.45, 1.0)
	_haptics_enabled = haptics
	modulate = Color(1.0, 1.0, 1.0, _hud_opacity)
	_apply_scheme_visuals()
	queue_redraw()

func _apply_scheme_visuals() -> void:
	var use_arrows := (_control_scheme == "arrows")
	if _btn_left != null:
		_btn_left.visible = use_arrows
		_btn_right.visible = use_arrows
		_btn_gas.visible = use_arrows
		_btn_rev.visible = use_arrows
	if not use_arrows:
		_left_held = false; _right_held = false
		_gas_held = false; _rev_held = false
		_sync_drive_axes()
	else:
		_joy_tid = -1
		_mouse_joy_active = false
		_joy_knob_off = Vector2.ZERO

func _haptic_pulse(ms: int = 16) -> void:
	if _haptics_enabled and OS.has_feature("mobile"):
		Input.vibrate_handheld(ms)

func _draw() -> void:
	if not visible or _control_scheme != "joystick":
		return
	var base_tex: Texture2D = load("res://textures/ui/joystick_base.png")
	var knob_tex: Texture2D = load("res://textures/ui/joystick_knob.png")
	if base_tex != null:
		draw_texture_rect(base_tex, Rect2(_joy_center - Vector2(_joy_radius, _joy_radius), Vector2(_joy_radius, _joy_radius) * 2.0), false, Color(1, 1, 1, 0.92))
	if knob_tex != null:
		var kr := _joy_radius * 0.42
		draw_texture_rect(knob_tex, Rect2(_joy_center + _joy_knob_off - Vector2(kr, kr), Vector2(kr, kr) * 2.0), false, Color(1, 1, 1, 0.96))

func _sync_drive_axes() -> void:
	drive_steer = (1.0 if _right_held else 0.0) - (1.0 if _left_held else 0.0)
	drive_throttle = (1.0 if _gas_held else 0.0) - (1.0 if _rev_held else 0.0)
	joy_vec = Vector2(drive_steer, -drive_throttle)

	if _btn_left != null:
		_btn_left.modulate = Color(1.25, 1.15, 0.9) if _left_held else Color.WHITE
	if _btn_right != null:
		_btn_right.modulate = Color(1.25, 1.15, 0.9) if _right_held else Color.WHITE
	if _btn_gas != null:
		_btn_gas.modulate = Color(1.25, 1.30, 1.1) if _gas_held else Color.WHITE
	if _btn_rev != null:
		_btn_rev.modulate = Color(1.25, 1.15, 0.9) if _rev_held else Color.WHITE

func _on_vis_changed() -> void:
	if visible:
		_layout_controls()
	else:
		_left_held = false; _right_held = false
		_gas_held = false; _rev_held = false
		_left_tid = -1; _right_tid = -1
		_gas_tid = -1; _rev_tid = -1
		_fire_tid = -1; _aim_tid = -1
		_t_left_tid = -1; _t_right_tid = -1
		_joy_tid = -1; _mouse_joy_active = false; _joy_knob_off = Vector2.ZERO
		_mouse_aim_active = false
		_mouse_active_btn = ""
		turret_hold = 0.0
		_sync_drive_axes()
		queue_redraw()
		fire_changed.emit(false)

func is_point_on_controls(pos: Vector2) -> bool:
	if _btn_left == null:
		return false
	if _control_scheme == "joystick" and pos.distance_to(_joy_center) <= _joy_radius + 28.0:
		return true
	for ctrl in [_btn_left, _btn_right, _btn_gas, _btn_rev, _btn_fire, _btn_mg, _btn_t_left, _btn_t_right, _aim_pad]:
		var c := ctrl as Control
		if c.visible and c.get_global_rect().grow(12.0).has_point(pos):
			return true
	return false

func set_ammo_state(ammo: int, max_ammo: int, _reload_t: float) -> void:
	if _btn_fire == null:
		return
	if ammo <= 0:
		_btn_fire.text = "ПУСТО\n0/%d" % max_ammo
		_btn_fire.modulate = Color(0.65, 0.65, 0.68, 0.85)
	else:
		_btn_fire.text = "ОГОНЬ\n%d/%d" % [ammo, max_ammo]
		_btn_fire.modulate = Color.WHITE

func set_auto_mg_state(enabled: bool) -> void:
	_mg_active = enabled
	if _btn_mg != null:
		_btn_mg.text = "ПКТ\n" + ("АВТО" if enabled else "ВЫКЛ")
		var bg := Color(0.48, 0.35, 0.10, 0.95) if enabled else Color(0.14, 0.17, 0.21, 0.90)
		var brd := Color(0.98, 0.80, 0.28, 1.0) if enabled else Color(0.45, 0.50, 0.58, 0.72)
		UiThemeHelper.style_button(_btn_mg, bg, brd, 13)

func _update_joystick(pt: Vector2) -> void:
	var off := pt - _joy_center
	if off.length() > _joy_radius:
		off = off.normalized() * _joy_radius
	_joy_knob_off = off
	drive_steer = clampf(off.x / maxf(1.0, _joy_radius), -1.0, 1.0)
	drive_throttle = clampf(-off.y / maxf(1.0, _joy_radius), -1.0, 1.0)
	joy_vec = Vector2(drive_steer, -drive_throttle)
	queue_redraw()

func _input(event: InputEvent) -> void:
	if not visible or _btn_left == null:
		return
	var use_arrows := (_control_scheme == "arrows")
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			if not use_arrows and _joy_tid == -1 and st.position.distance_to(_joy_center) <= _joy_radius + 32.0:
				_joy_tid = st.index; _update_joystick(st.position); _haptic_pulse(12)
			elif use_arrows and _btn_left.get_global_rect().grow(14.0).has_point(st.position) and _left_tid == -1:
				_left_tid = st.index; _left_held = true; _sync_drive_axes()
			elif use_arrows and _btn_right.get_global_rect().grow(14.0).has_point(st.position) and _right_tid == -1:
				_right_tid = st.index; _right_held = true; _sync_drive_axes()
			elif use_arrows and _btn_gas.get_global_rect().grow(14.0).has_point(st.position) and _gas_tid == -1:
				_gas_tid = st.index; _gas_held = true; _sync_drive_axes()
			elif use_arrows and _btn_rev.get_global_rect().grow(14.0).has_point(st.position) and _rev_tid == -1:
				_rev_tid = st.index; _rev_held = true; _sync_drive_axes()
			elif _btn_fire.get_global_rect().grow(14.0).has_point(st.position) and _fire_tid == -1:
				_fire_tid = st.index; fire_changed.emit(true); _haptic_pulse(22)
			elif _btn_t_left.get_global_rect().grow(10.0).has_point(st.position) and _t_left_tid == -1:
				_t_left_tid = st.index; turret_hold = 1.0
			elif _btn_t_right.get_global_rect().grow(10.0).has_point(st.position) and _t_right_tid == -1:
				_t_right_tid = st.index; turret_hold = -1.0
			elif _aim_pad.get_global_rect().grow(14.0).has_point(st.position) and _aim_tid == -1:
				_aim_tid = st.index
		else:
			if st.index == _joy_tid:
				_joy_tid = -1; _joy_knob_off = Vector2.ZERO; drive_steer = 0.0; drive_throttle = 0.0; joy_vec = Vector2.ZERO; queue_redraw()
			elif st.index == _left_tid:
				_left_tid = -1; _left_held = false; _sync_drive_axes()
			elif st.index == _right_tid:
				_right_tid = -1; _right_held = false; _sync_drive_axes()
			elif st.index == _gas_tid:
				_gas_tid = -1; _gas_held = false; _sync_drive_axes()
			elif st.index == _rev_tid:
				_rev_tid = -1; _rev_held = false; _sync_drive_axes()
			elif st.index == _fire_tid:
				_fire_tid = -1; fire_changed.emit(false)
			elif st.index == _t_left_tid:
				_t_left_tid = -1
				if turret_hold > 0.0:
					turret_hold = -1.0 if _t_right_tid != -1 else 0.0
			elif st.index == _t_right_tid:
				_t_right_tid = -1
				if turret_hold < 0.0:
					turret_hold = 1.0 if _t_left_tid != -1 else 0.0
			elif st.index == _aim_tid:
				_aim_tid = -1
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if sd.index == _joy_tid:
			_update_joystick(sd.position)
		elif sd.index == _aim_tid:
			turret_nudge.emit(-sd.relative.x * 0.011)
	elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				if not use_arrows and mb.position.distance_to(_joy_center) <= _joy_radius + 24.0:
					_mouse_active_btn = "joy"; _mouse_joy_active = true; _update_joystick(mb.position)
				elif use_arrows and _btn_left.get_global_rect().grow(8.0).has_point(mb.position):
					_mouse_active_btn = "left"; _left_held = true; _sync_drive_axes()
				elif use_arrows and _btn_right.get_global_rect().grow(8.0).has_point(mb.position):
					_mouse_active_btn = "right"; _right_held = true; _sync_drive_axes()
				elif use_arrows and _btn_gas.get_global_rect().grow(8.0).has_point(mb.position):
					_mouse_active_btn = "gas"; _gas_held = true; _sync_drive_axes()
				elif use_arrows and _btn_rev.get_global_rect().grow(8.0).has_point(mb.position):
					_mouse_active_btn = "rev"; _rev_held = true; _sync_drive_axes()
				elif _btn_fire.get_global_rect().grow(8.0).has_point(mb.position):
					_mouse_active_btn = "fire"; fire_changed.emit(true)
				elif _btn_t_left.get_global_rect().grow(8.0).has_point(mb.position):
					_mouse_active_btn = "t_left"; turret_hold = 1.0
				elif _btn_t_right.get_global_rect().grow(8.0).has_point(mb.position):
					_mouse_active_btn = "t_right"; turret_hold = -1.0
				elif _aim_pad.get_global_rect().grow(10.0).has_point(mb.position):
					_mouse_active_btn = "aim"; _mouse_aim_active = true
			else:
				match _mouse_active_btn:
					"joy":
						_mouse_joy_active = false; _joy_knob_off = Vector2.ZERO; drive_steer = 0.0; drive_throttle = 0.0; joy_vec = Vector2.ZERO; queue_redraw()
					"left":
						_left_held = false; _sync_drive_axes()
					"right":
						_right_held = false; _sync_drive_axes()
					"gas":
						_gas_held = false; _sync_drive_axes()
					"rev":
						_rev_held = false; _sync_drive_axes()
					"fire":
						fire_changed.emit(false)
					"t_left":
						if turret_hold > 0.0:
							turret_hold = 0.0
					"t_right":
						if turret_hold < 0.0:
							turret_hold = 0.0
					"aim":
						_mouse_aim_active = false
				_mouse_active_btn = ""
	elif event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION:
		var mm := event as InputEventMouseMotion
		if _mouse_joy_active:
			_update_joystick(mm.position)
		elif _mouse_aim_active:
			turret_nudge.emit(-mm.relative.x * 0.011)
