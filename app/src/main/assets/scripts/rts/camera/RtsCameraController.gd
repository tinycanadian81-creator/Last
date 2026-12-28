extends Camera3D
class_name RtsCameraController

# Phase 1 foundation for isometric RTS camera:
# - smooth zoom (22..110m) with dynamic pitch curve
# - touch pan/drag and two-finger pinch zoom + twist rotation
# - map bounds clamping using GameConfig
# - preserves focus/zoom/yaw across Galaxy Z Fold4 fold/unfold resize

signal zoom_changed(new_zoom: float)
signal camera_rotated(new_yaw_rad: float)
signal focus_changed(new_focus: Vector3)

const Cfg := preload("res://scripts/core/GameConfig.gd")

const MIN_ZOOM := 22.0
const MAX_ZOOM := 110.0
const MIN_PITCH_DEG := 38.0
const MAX_PITCH_DEG := 64.0
const PAN_SPEED_FACTOR := 0.00145

var bounds_min_x: float = Cfg.MAP_MIN_X
var bounds_max_x: float = Cfg.MAP_MAX_X
var bounds_min_z: float = Cfg.MAP_MIN_Z
var bounds_max_z: float = Cfg.MAP_MAX_Z

var target_focus: Vector3 = Vector3(-1402.0, 0.0, 2.0)
var _cur_focus: Vector3 = Vector3(-1402.0, 0.0, 2.0)
var target_zoom: float = 42.0
var _cur_zoom: float = 42.0
var target_yaw: float = -0.46 # ~ -26 deg classic isometric diagonal
var _cur_yaw: float = -0.46

var follow_target: Node3D = null
var pan_velocity: Vector3 = Vector3.ZERO
var input_enabled: bool = true

var _touches: Dictionary = {} # finger_index -> Vector2
var _prev_pinch_dist: float = -1.0
var _prev_pinch_angle: float = 0.0
var _has_prev_pinch_angle: bool = false
var _last_vp_size: Vector2 = Vector2.ZERO
var _emit_accum: float = 0.0

func _ready() -> void:
	fov = 44.0
	near = 1.2
	far = 460.0
	_cur_focus = _clamp_focus(target_focus)
	target_focus = _cur_focus
	_cur_zoom = clampf(target_zoom, MIN_ZOOM, MAX_ZOOM)
	target_zoom = _cur_zoom
	_cur_yaw = target_yaw
	var vp := get_viewport()
	if vp != null:
		_last_vp_size = vp.get_visible_rect().size
		if not vp.size_changed.is_connected(_on_viewport_size_changed):
			vp.size_changed.connect(_on_viewport_size_changed)
	_apply_camera_transform()

func _exit_tree() -> void:
	var vp := get_viewport()
	if vp != null and vp.size_changed.is_connected(_on_viewport_size_changed):
		vp.size_changed.disconnect(_on_viewport_size_changed)

func set_bounds(min_x: float, max_x: float, min_z: float, max_z: float) -> void:
	bounds_min_x = min_x
	bounds_max_x = max_x
	bounds_min_z = min_z
	bounds_max_z = max_z
	target_focus = _clamp_focus(target_focus)
	_cur_focus = _clamp_focus(_cur_focus)

func snap_to(pos: Vector3, zoom_override: float = -1.0, yaw_override: float = INF) -> void:
	follow_target = null
	pan_velocity = Vector3.ZERO
	target_focus = _clamp_focus(pos)
	_cur_focus = target_focus
	if zoom_override >= 0.0:
		target_zoom = clampf(zoom_override, MIN_ZOOM, MAX_ZOOM)
		_cur_zoom = target_zoom
	if is_finite(yaw_override):
		target_yaw = wrapf(yaw_override, -PI, PI)
		_cur_yaw = target_yaw
	_apply_camera_transform()
	_emit_bus_moved()

func focus_on(pos: Vector3) -> void:
	follow_target = null
	target_focus = _clamp_focus(pos)
	focus_changed.emit(target_focus)

func set_zoom(dist: float) -> void:
	var clamped := clampf(dist, MIN_ZOOM, MAX_ZOOM)
	if absf(clamped - target_zoom) > 0.05:
		target_zoom = clamped
		zoom_changed.emit(target_zoom)

func set_yaw(yaw_rad: float) -> void:
	target_yaw = wrapf(yaw_rad, -PI, PI)
	camera_rotated.emit(target_yaw)

func reset_north() -> void:
	set_yaw(-0.46)

func pan_by_screen_delta(screen_delta: Vector2) -> void:
	follow_target = null
	var pan_scale := _cur_zoom * PAN_SPEED_FACTOR
	var right := Vector3(cos(_cur_yaw), 0.0, -sin(_cur_yaw))
	var fwd := Vector3(-sin(_cur_yaw), 0.0, -cos(_cur_yaw))
	var delta_world := (-right * screen_delta.x + fwd * screen_delta.y) * pan_scale
	target_focus = _clamp_focus(target_focus + delta_world)
	pan_velocity = delta_world * 12.0

func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled or not current:
		return
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			_touches[st.index] = st.position
		else:
			_touches.erase(st.index)
			if _touches.size() < 2:
				_prev_pinch_dist = -1.0
				_has_prev_pinch_angle = false
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if not _touches.has(sd.index):
			_touches[sd.index] = sd.position
			return
		var prev_pos: Vector2 = _touches[sd.index]
		_touches[sd.index] = sd.position
		if _touches.size() == 1:
			pan_by_screen_delta(sd.position - prev_pos)
		elif _touches.size() == 2:
			_handle_two_finger_gesture()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed:
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
				set_zoom(target_zoom - 5.0)
			elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				set_zoom(target_zoom + 5.0)

func _handle_two_finger_gesture() -> void:
	var pts := _touches.values()
	var p0 := pts[0] as Vector2
	var p1 := pts[1] as Vector2
	var dist := p0.distance_to(p1)
	if _prev_pinch_dist > 12.0 and dist > 12.0:
		set_zoom(target_zoom + (_prev_pinch_dist - dist) * 0.08)
	_prev_pinch_dist = dist

	var vec := p1 - p0
	if vec.length_squared() > 2500.0:
		var ang := vec.angle()
		if _has_prev_pinch_angle:
			var delta_ang := wrapf(ang - _prev_pinch_angle, -PI, PI)
			if absf(delta_ang) > 0.004 and absf(delta_ang) < 0.35:
				set_yaw(target_yaw - delta_ang * 0.85)
		_prev_pinch_angle = ang
		_has_prev_pinch_angle = true

func _process(delta: float) -> void:
	if not current:
		return
	var dt := minf(delta, 0.05)
	if follow_target != null and is_instance_valid(follow_target):
		target_focus = _clamp_focus(follow_target.position)
	elif pan_velocity.length_squared() > 0.01 and _touches.is_empty():
		target_focus = _clamp_focus(target_focus + pan_velocity * dt)
		pan_velocity = pan_velocity.move_toward(Vector3.ZERO, 28.0 * dt)

	_cur_focus = _cur_focus.lerp(target_focus, clampf(dt * 8.5, 0.0, 1.0))
	_cur_zoom = lerpf(_cur_zoom, target_zoom, clampf(dt * 7.5, 0.0, 1.0))
	_cur_yaw = lerp_angle(_cur_yaw, target_yaw, clampf(dt * 8.0, 0.0, 1.0))
	_apply_camera_transform()

	_emit_accum += dt
	if _emit_accum >= 0.15:
		_emit_accum = 0.0
		_emit_bus_moved()

func _apply_camera_transform() -> void:
	var t_zoom := clampf((_cur_zoom - MIN_ZOOM) / maxf(1.0, MAX_ZOOM - MIN_ZOOM), 0.0, 1.0)
	var pitch_deg := lerpf(MIN_PITCH_DEG, MAX_PITCH_DEG, t_zoom)
	var pitch_rad := deg_to_rad(pitch_deg)
	var horiz := cos(pitch_rad) * _cur_zoom
	var vert := sin(pitch_rad) * _cur_zoom
	var offset := Vector3(sin(_cur_yaw) * horiz, vert, cos(_cur_yaw) * horiz)
	position = _cur_focus + offset
	look_at(_cur_focus + Vector3(0.0, 0.8, 0.0), Vector3.UP)

func _clamp_focus(p: Vector3) -> Vector3:
	return Vector3(
		clampf(p.x, bounds_min_x, bounds_max_x),
		0.0,
		clampf(p.z, bounds_min_z, bounds_max_z)
	)

func _on_viewport_size_changed() -> void:
	var vp := get_viewport()
	if vp == null:
		return
	var sz := vp.get_visible_rect().size
	if sz == _last_vp_size or sz.y <= 0.0:
		return
	_last_vp_size = sz
	var aspect := sz.x / sz.y
	# Slightly widen FOV on narrow folded displays while preserving focus/zoom/yaw.
	fov = 48.0 if aspect < 1.35 else 44.0
	_apply_camera_transform()

func screen_to_ground(screen_pos: Vector2, ground_y: float = 0.0) -> Variant:
	var ro := project_ray_origin(screen_pos)
	var rd := project_ray_normal(screen_pos)
	var plane := Plane(Vector3.UP, ground_y)
	return plane.intersects_ray(ro, rd)

func get_state_snapshot() -> Dictionary:
	return {
		"focus": [target_focus.x, target_focus.y, target_focus.z],
		"zoom": target_zoom,
		"yaw": target_yaw,
	}

func restore_state_snapshot(snap: Dictionary) -> void:
	var f_arr: Variant = snap.get("focus", null)
	var pos := target_focus
	if f_arr is Array and (f_arr as Array).size() >= 3:
		var fa := f_arr as Array
		pos = Vector3(float(fa[0]), float(fa[1]), float(fa[2]))
	var z := float(snap.get("zoom", target_zoom))
	var y := float(snap.get("yaw", target_yaw))
	snap_to(pos, z, y)

func _emit_bus_moved() -> void:
	var bus := get_node_or_null("/root/EventBus")
	if bus != null and bus.has_signal("rts_camera_moved"):
		bus.emit_signal("rts_camera_moved", _cur_focus, _cur_zoom, _cur_yaw)
