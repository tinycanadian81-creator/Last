extends Node3D
class_name TigrSupportUnit

signal commander_arrived()

var role: String = "gun_support" # "gun_support" | "commander"
var state: String = "hidden"     # hidden | driving | escorting | arrived
var model_refs: Dictionary = {}
var yaw: float = 0.0
var speed: float = 0.0
var _gun_cd: float = 0.0
var ammo: int = 300
var _reloading: bool = false
var _smoke_cd: float = 0.0
var _target_dest: Vector3 = Vector3.ZERO
var _drive_waypoints: Array[Vector3] = []
var _wp_idx: int = 0
var _goal_smooth: Vector3 = Vector3.ZERO
var _goal_init: bool = false
var _avoid_yaw: float = 0.0

func configure(p_role: String) -> void:
	role = p_role
	for ch in get_children():
		ch.queue_free()
	model_refs = TigrBuilder.build(role)
	add_child(model_refs["root"])
	visible = false
	state = "hidden"

func dispatch_reinforcement(spawn_pos: Vector3, rally_pos: Vector3) -> void:
	position = spawn_pos
	_target_dest = rally_pos
	_drive_waypoints = [
		Vector3(spawn_pos.x + 14.0, 0.0, clampf(rally_pos.z, -18.0, 18.0)),
		rally_pos,
	]
	_wp_idx = 0
	_goal_init = false
	visible = true
	state = "driving"

func dispatch_commander(start_pos: Vector3, dest_pos: Vector3) -> void:
	position = start_pos
	_target_dest = dest_pos
	_drive_waypoints = [
		Vector3(-25.0, 0.0, 2.0),
		dest_pos,
	]
	_wp_idx = 0
	_goal_init = false
	visible = true
	state = "driving"

func tick(dt: float, player: Node, zombie_sys: Node, proj_sys: Node, world_physics: Node, effects: Node, audio: Node) -> void:
	if state == "hidden":
		return

	var goal := _target_dest
	if state == "driving" and _wp_idx < _drive_waypoints.size():
		goal = _drive_waypoints[_wp_idx]
	elif state == "escorting" and player != null:
		var p_pos: Vector3 = player.position
		var offset := Vector3(14.0, 0.0, 0.0) # convoy lead, ahead of player
		goal = Vector3(clampf(p_pos.x + offset.x, -1430.0, 190.0), 0.0, clampf(p_pos.z + offset.z, -125.0, 125.0))
		if _reloading:
			goal = Vector3(-1406.0, 0.0, 8.0)
			if position.distance_to(goal) < 12.0:
				ammo = 300
				_reloading = false

	# Damped goal: the escort slot jumps when the player turns or a
	# waypoint flips; steering at the raw goal made the Tigr jerk at
	# the gate and on the highway. Chase a smoothed goal instead.
	if not _goal_init:
		_goal_smooth = goal
		_goal_init = true
	else:
		var gk := 1.0 - exp(-dt * (2.6 if state == "driving" else 1.7))
		_goal_smooth = _goal_smooth.lerp(goal, gk)
	var delta := _goal_smooth - position
	delta.y = 0.0
	var dist := delta.length()
	var raw_dist := Vector2(goal.x - position.x, goal.z - position.z).length()

	var max_spd := 13.5 if state == "driving" else 11.5
	var desired_spd := 0.0
	if dist > 4.2:
		# Ease in/out: full speed far away, gentle arrival, and slow
		# for sharp heading changes instead of snapping the nose.
		desired_spd = minf(max_spd, dist * 1.15)
		var desired_yaw := atan2(-delta.x, -delta.z)
		# Ray/feeler obstacle avoidance, itself damped so the feeler
		# flipping sides does not whip the steering.
		var avoid_target := 0.0
		if world_physics != null and world_physics.has_method("is_point_blocked"):
			var f_pt := position + Vector3(-sin(desired_yaw), 0.0, -cos(desired_yaw)) * 4.5
			if world_physics.is_point_blocked(f_pt.x, f_pt.z, 1.3):
				var ly := desired_yaw + 0.65
				var ry := desired_yaw - 0.65
				var l_blk: bool = bool(world_physics.is_point_blocked(position.x - sin(ly) * 4.5, position.z - cos(ly) * 4.5, 1.2))
				var r_blk: bool = bool(world_physics.is_point_blocked(position.x - sin(ry) * 4.5, position.z - cos(ry) * 4.5, 1.2))
				if not l_blk:
					avoid_target = 0.65
				elif not r_blk:
					avoid_target = -0.65
		_avoid_yaw = lerpf(_avoid_yaw, avoid_target, 1.0 - exp(-dt * 3.0))
		desired_yaw = wrapf(desired_yaw + _avoid_yaw, -PI, PI)
		var diff := wrapf(desired_yaw - yaw, -PI, PI)
		# Turn rate falls with speed (no 150 deg/s nose snaps at pace).
		var turn_rate := lerpf(2.2, 0.85, clampf(speed / max_spd, 0.0, 1.0))
		yaw = wrapf(yaw + clampf(diff * (1.0 - exp(-dt * 4.5)),
			-turn_rate * dt, turn_rate * dt), -PI, PI)
		desired_spd *= clampf(1.15 - absf(diff) * 0.55, 0.35, 1.0)
		for sp in model_refs.get("steer_pivots", []):
			var spn := sp as Node3D
			spn.rotation.y = lerpf(spn.rotation.y,
				clampf(diff, -0.35, 0.35), 1.0 - exp(-dt * 6.0))
	elif state == "driving" and raw_dist <= 5.2:
		if _wp_idx + 1 < _drive_waypoints.size():
			_wp_idx += 1
		else:
			if role == "commander":
				state = "arrived"
				commander_arrived.emit()
			else:
				state = "escorting"

	# Asymmetric accel/brake, exponential so speed changes ease out.
	var accel_k := 1.0 - exp(-dt * (1.6 if desired_spd > speed else 2.6))
	speed = lerpf(speed, desired_spd, accel_k)
	if desired_spd < 0.05 and speed < 0.08:
		speed = 0.0
	var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var next_pos := position + fwd * (speed * dt)
	next_pos.y = 0.0

	if world_physics != null and world_physics.has_method("resolve_obb"):
		var p_pos: Vector3 = player.position if player != null else Vector3(9999, 0, 9999)
		var p_r := float(player.get_hull_radius()) if (player != null and player.has_method("get_hull_radius")) else 0.0
		var obb: Dictionary = world_physics.resolve_obb(next_pos, yaw, 1.25, 2.45, p_pos, p_r)
		next_pos = obb["pos"]
		if bool(obb.get("hit", false)):
			speed *= 0.45

	position = next_pos
	rotation.y = yaw

	var bp: Node3D = model_refs.get("body_pivot", null)
	if bp != null:
		bp.position.y = sin(Time.get_ticks_msec() * 0.012) * 0.03 * clampf(speed / 8.0, 0.0, 1.0)
		bp.rotation.z = sin(Time.get_ticks_msec() * 0.009) * 0.015 * clampf(speed / 8.0, 0.0, 1.0)
	var w_roll := -(speed * dt) / 0.56
	for w in model_refs.get("wheels", []):
		(w as Node3D).rotation.x += w_roll

	_smoke_cd -= dt
	if _smoke_cd <= 0.0 and effects != null:
		_smoke_cd = 0.14 if speed > 1.0 else 0.30
		var ex: Node3D = model_refs.get("exhaust", null)
		if ex != null:
			effects.spawn_smoke(ex.global_position, -fwd * 1.4 + Vector3(0, 1.1, 0), Color(0.28, 0.29, 0.31), 0.44, 0.65)

	if role == "gun_support" and zombie_sys != null and zombie_sys.has_method("find_nearest"):
		var tgt: Dictionary = zombie_sys.find_nearest(position, 38.0)
		var turret: Node3D = model_refs.get("turret", null)
		var muzzle: Node3D = model_refs.get("muzzle", null)
		if not tgt.is_empty() and turret != null and muzzle != null:
			var zp: Vector3 = (tgt["pos"] as Vector3) + Vector3(0.0, 0.95, 0.0)
			var td := zp - turret.global_position
			var want_y := atan2(-td.x, -td.z)
			turret.rotation.y = lerp_angle(turret.rotation.y,
				wrapf(want_y - yaw, -PI, PI), 1.0 - exp(-dt * 7.0))
			_gun_cd -= dt
			if _gun_cd <= 0.0 and ammo > 0:
				ammo -= 1
				if ammo <= 0:
					_reloading = true
				_gun_cd = 0.115
				var mp := muzzle.global_position
				var dir := (zp - mp).normalized()
				if effects != null:
					effects.spawn_muzzle_flash(mp, dir, 0.65)
					effects.spawn_muzzle_smoke(mp, dir, 0.45)
				if audio != null and audio.has_method("play_mg"):
					audio.play_mg(false)
				if proj_sys != null and proj_sys.has_method("spawn"):
					proj_sys.spawn(mp, dir, 96.0, 18.0, 0.0, "kord_127")
