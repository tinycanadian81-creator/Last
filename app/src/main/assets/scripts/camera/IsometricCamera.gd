extends Camera3D
class_name IsometricCamera

signal pinch_zoom_changed(new_zoom: float)

const MIN_ZOOM := 20.0
const MAX_ZOOM := 54.0

var target_pos: Vector3 = Vector3(-506.0, 0.0, 1.0)
var zoom_dist: float = 34.0
var _cur_zoom: float = 34.0
var _look_ahead: Vector3 = Vector3.ZERO
var _shake: float = 0.0

var _touches: Dictionary = {} # finger_index -> Vector2
var _prev_pinch_dist: float = -1.0
var _prev_mid: Vector2 = Vector2.ZERO
# Free orbit around the vehicle: two-finger drag rotates (pinch still
# zooms), Q/E rotate on keyboard, double-tap resets to the default view.
var orbit_yaw: float = -0.464 # matches the original fixed offset
var orbit_pitch: float = 0.815 # elevation angle, radians
const DEFAULT_YAW := -0.464
const DEFAULT_PITCH := 0.815
var _last_tap_msec: int = 0

func _ready() -> void:
	fov = 44.0
	near = 0.8
	far = 380.0
	_cur_zoom = zoom_dist
	current = true

func add_shake(amount: float) -> void:
	_shake = minf(1.8, _shake + amount)

func snap_to(pos: Vector3) -> void:
	target_pos = pos
	_look_ahead = Vector3.ZERO
	_cur_zoom = zoom_dist
	_apply_transform(0.0)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			_touches[st.index] = st.position
		else:
			_touches.erase(st.index)
			if _touches.size() < 2:
				_prev_pinch_dist = -1.0
		if st.pressed and _touches.size() == 1:
			var now := Time.get_ticks_msec()
			if now - _last_tap_msec < 320:
				orbit_yaw = DEFAULT_YAW
				orbit_pitch = DEFAULT_PITCH
			_last_tap_msec = now
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if _touches.has(sd.index):
			_touches[sd.index] = sd.position
			if _touches.size() == 2:
				var pts := _touches.values()
				var dist := (pts[0] as Vector2).distance_to(pts[1] as Vector2)
				if _prev_pinch_dist > 10.0 and dist > 10.0:
					var delta_d := _prev_pinch_dist - dist
					var new_z := clampf(zoom_dist + delta_d * 0.055, MIN_ZOOM, MAX_ZOOM)
					if absf(new_z - zoom_dist) > 0.05:
						zoom_dist = new_z
						pinch_zoom_changed.emit(zoom_dist)
				_prev_pinch_dist = dist
				var mid: Vector2 = (pts[0] as Vector2 + pts[1] as Vector2) * 0.5
				if _prev_mid != Vector2.ZERO:
					var dm := mid - _prev_mid
					orbit_yaw -= dm.x * 0.006
					orbit_pitch = clampf(orbit_pitch + dm.y * 0.004, 0.35, 1.25)
				_prev_mid = mid
			else:
				_prev_mid = Vector2.ZERO

func _process(dt: float) -> void:
	if Input.is_key_pressed(KEY_Q):
		orbit_yaw += dt * 1.6
	if Input.is_key_pressed(KEY_E):
		orbit_yaw -= dt * 1.6
	if Input.is_key_pressed(KEY_R):
		orbit_pitch = clampf(orbit_pitch + dt * 0.8, 0.35, 1.25)
	if Input.is_key_pressed(KEY_F):
		orbit_pitch = clampf(orbit_pitch - dt * 0.8, 0.35, 1.25)

func tick(dt: float, focus_pos: Vector3, velocity_vec: Vector3 = Vector3.ZERO, aim_dir: Vector3 = Vector3.ZERO, speed_mag: float = 0.0) -> void:
	# Smooth velocity + turret look-ahead so road ahead stays readable at full speed
	var desired_ahead := velocity_vec * 0.42 + aim_dir * 2.2
	desired_ahead.y = 0.0
	if desired_ahead.length() > 9.5:
		desired_ahead = desired_ahead.normalized() * 9.5
	_look_ahead = _look_ahead.lerp(desired_ahead, clampf(dt * 3.8, 0.0, 1.0))

	var goal := focus_pos + _look_ahead
	target_pos = target_pos.lerp(goal, clampf(dt * 6.0, 0.0, 1.0))

	# Dynamic zoom-out on high speed (up to +6.5m)
	var spd_zoom := clampf(speed_mag / 16.5, 0.0, 1.0) * 6.5
	_cur_zoom = lerpf(_cur_zoom, clampf(zoom_dist + spd_zoom, MIN_ZOOM, MAX_ZOOM + 6.5), clampf(dt * 3.5, 0.0, 1.0))

	if _shake > 0.0:
		_shake = maxf(0.0, _shake - dt * 3.8)
	_apply_transform(dt)

func _apply_transform(_dt: float) -> void:
	var horiz := cos(orbit_pitch)
	var offset := Vector3(sin(orbit_yaw) * horiz, sin(orbit_pitch), cos(orbit_yaw) * horiz) * _cur_zoom
	var jitter := Vector3.ZERO
	if _shake > 0.01:
		jitter = Vector3(randf_range(-1.0, 1.0), randf_range(-0.6, 0.6), randf_range(-1.0, 1.0)) * (_shake * 0.45)
	position = target_pos + offset + jitter
	look_at(target_pos + Vector3(0.0, 1.2, 0.0), Vector3.UP)
