extends Node3D
class_name FactoryRescueGroup

signal factory_rescued()

const Cfg := preload("res://scripts/core/GameConfig.gd")
const SPAWN_POS := Vector3(-135.0, 0.0, 0.0)
const EXIT_POS := Vector3(-135.0, 0.0, 0.0)
const EXIT_X_THRESHOLD := -125.0
const PICKUP_STOP_OFFSET := Vector3(0.0, 0.0, 5.0)
const TURN_X_OFFSET := -2.0

const KAMAZ_HALF_W := 1.35
const KAMAZ_HALF_L := 3.35
const WHEEL_RADIUS := 0.58
const ARRIVE_SPEED := 13.0
const DEPART_SPEED := 14.0
const TURN_RATE := 2.4
const WP_REACH_DIST := 2.6
const INTERMEDIATE_WP_REACH_DIST := 6.0
const PICKUP_BOARD_DIST := 7.0
const PICKUP_EARLY_BOARD_DIST := 14.0

const BOARDING_RADIUS := 2.6
const BOARDING_SPEED := 4.4
const BOARDING_TIMEOUT_SEC := 8.5
const MAX_BOARDING_RETRIES := 1

const LOOKAHEAD_DIST := 6.0
const SHORT_LOOKAHEAD_DIST := 3.0
const PROBE_RADIUS := 1.50
const STUCK_PROGRESS_DIST := 0.75
const STUCK_TIMEOUT_SEC := 1.6
const REVERSE_DURATION_SEC := 0.85
const MAX_STUCK_RETRIES := 4
const BLOCKED_COOLDOWN_SEC := 2.5
const MAX_BLOCKED_CYCLES := 2
const MAX_TRANSIT_WARN_SEC := 55.0

var state: String = "waiting" # waiting | convoy_arriving | boarding | departing | blocked | done | failed
var kamaz_refs: Dictionary = {}
var kamaz_node: Node3D = null
var kamaz_yaw: float = 0.0
var vips: Array[Dictionary] = []
var pickup_pos: Vector3 = Vector3(58.0, 0.0, -40.0)
var boarded_count: int = 0
var is_route_blocked: bool = false

var _timer: float = 0.0
var _transit_timer: float = 0.0
var _wp_timer: float = 0.0
var _transit_warned: bool = false
var _waypoints: Array[Vector3] = []
var _wp_idx: int = 0
var _stuck_anchor: Vector3 = Vector3.ZERO
var _stuck_timer: float = 0.0
var _stuck_retries: int = 0
var _reverse_timer: float = 0.0
var _avoid_side: float = 1.0
var _blocked_cycles: int = 0
var _blocked_cooldown_timer: float = 0.0
var _blocked_prev_state: String = ""
var _boarding_retries: int = 0

func setup(p_pickup_pos: Vector3) -> void:
	clear_group()
	pickup_pos = p_pickup_pos
	var m_suit := StandardMaterial3D.new(); m_suit.albedo_color = Color(0.16, 0.18, 0.24)
	var m_coat := StandardMaterial3D.new(); m_coat.albedo_color = Color(0.28, 0.34, 0.42)
	var m_skin := StandardMaterial3D.new(); m_skin.albedo_color = Color(0.86, 0.70, 0.58)
	var m_hat := StandardMaterial3D.new(); m_hat.albedo_color = Color(0.95, 0.68, 0.14)

	for i in 4:
		var n := Node3D.new()
		n.position = pickup_pos + Vector3(-2.5 + float(i) * 1.6, 0.0, -1.5)
		add_child(n)
		var torso := _box(Vector3(0.42, 0.58, 0.24), m_suit if (i % 2 == 0) else m_coat)
		torso.position = Vector3(0.0, 0.96, 0.0)
		n.add_child(torso)
		var leg := _box(Vector3(0.32, 0.68, 0.20), m_suit)
		leg.position = Vector3(0.0, 0.34, 0.0)
		n.add_child(leg)
		var head := _box(Vector3(0.22, 0.22, 0.22), m_skin)
		head.position = Vector3(0.0, 1.38, 0.0)
		n.add_child(head)
		if i > 0:
			var helm := _box(Vector3(0.26, 0.10, 0.26), m_hat)
			helm.position = Vector3(0.0, 1.50, 0.0)
			n.add_child(helm)
		vips.append({"node": n, "boarded": false, "invalid": false})

	kamaz_refs = KamazBuilder.build()
	kamaz_node = kamaz_refs.get("root", null) as Node3D
	if kamaz_node != null and is_instance_valid(kamaz_node):
		kamaz_node.position = SPAWN_POS
		kamaz_yaw = -PI * 0.5
		kamaz_node.rotation.y = kamaz_yaw
		kamaz_node.visible = false
		add_child(kamaz_node)
	else:
		push_error("[DIAG][M3] FactoryRescueGroup.setup: KamazBuilder failed to create root node")
	state = "waiting"
	boarded_count = 0

func clear_group() -> void:
	for ch in get_children():
		ch.queue_free()
	vips.clear()
	kamaz_refs.clear()
	kamaz_node = null
	_waypoints.clear()
	_wp_idx = 0
	boarded_count = 0
	is_route_blocked = false
	_timer = 0.0
	_transit_timer = 0.0
	_wp_timer = 0.0
	_transit_warned = false
	_stuck_anchor = Vector3.ZERO
	_stuck_timer = 0.0
	_stuck_retries = 0
	_reverse_timer = 0.0
	_avoid_side = 1.0
	_blocked_cycles = 0
	_blocked_cooldown_timer = 0.0
	_blocked_prev_state = ""
	_boarding_retries = 0

func get_boarded_count() -> int:
	return boarded_count

func get_total_vips() -> int:
	return vips.size()

func call_kamaz_convoy() -> void:
	if state != "waiting":
		return
	if kamaz_node == null or not is_instance_valid(kamaz_node):
		push_error("[DIAG][M3] FactoryRescueGroup.call_kamaz_convoy: kamaz_node invalid (state=%s)" % state)
		state = "failed"
		return
	kamaz_node.position = SPAWN_POS
	kamaz_yaw = -PI * 0.5
	kamaz_node.rotation.y = kamaz_yaw
	kamaz_node.visible = true
	_waypoints = _build_arrive_waypoints()
	_wp_idx = 0
	_reset_motion_guards()
	_transit_timer = 0.0
	_transit_warned = false
	_blocked_cycles = 0
	_blocked_prev_state = ""
	_boarding_retries = 0
	is_route_blocked = false
	state = "convoy_arriving"
	_timer = 0.0
	print("[DIAG][M3] FactoryRescueGroup.call_kamaz_convoy started pickup=%s wp=%s" % [str(pickup_pos), str(_waypoints)])

func tick(dt: float, t: float, player: Node, world_physics: Node) -> void:
	if dt <= 0.0 or state == "done" or state == "failed":
		return

	if state == "waiting":
		for i in vips.size():
			var n: Node3D = vips[i].get("node", null) as Node3D
			if n != null and is_instance_valid(n):
				n.position.y = absf(sin(t * 2.2 + float(i))) * 0.04
		return

	if kamaz_node == null or not is_instance_valid(kamaz_node):
		push_error("[DIAG][M3] FactoryRescueGroup.tick: kamaz_node lost in state=%s" % state)
		state = "failed"
		is_route_blocked = false
		return

	var valid_player: Node = player if (player != null and is_instance_valid(player)) else null
	var valid_physics: Node = world_physics if (world_physics != null and is_instance_valid(world_physics)) else null

	if state == "convoy_arriving":
		_tick_transit(dt, ARRIVE_SPEED, valid_player, valid_physics, true)
	elif state == "boarding":
		_tick_boarding(dt)
	elif state == "departing":
		_tick_transit(dt, DEPART_SPEED, valid_player, valid_physics, false)
	elif state == "blocked":
		_tick_blocked(dt, valid_player, valid_physics)

func _tick_transit(dt: float, spd: float, player: Node, world_physics: Node, is_arrive: bool) -> void:
	_transit_timer += dt
	if not _transit_warned and _transit_timer > MAX_TRANSIT_WARN_SEC:
		_transit_warned = true
		push_warning("[DIAG][M3] KamAZ slow transit state=%s elapsed=%.1fs pos=%s wp_idx=%d/%d" % [state, _transit_timer, str(kamaz_node.position), _wp_idx, _waypoints.size()])

	if _waypoints.is_empty():
		_waypoints = _build_arrive_waypoints() if is_arrive else _build_depart_waypoints()
		_wp_idx = 0

	if not is_arrive and kamaz_node.position.x <= EXIT_X_THRESHOLD:
		_complete_evacuation()
		return

	if is_arrive and _wp_idx >= _waypoints.size() - 1:
		var flat_d_pickup := _flat_dist(kamaz_node.position, pickup_pos)
		if flat_d_pickup < PICKUP_BOARD_DIST:
			_start_boarding("near_pickup")
			return

	while _wp_idx < _waypoints.size():
		var reach_dist := INTERMEDIATE_WP_REACH_DIST if _wp_idx < _waypoints.size() - 1 else WP_REACH_DIST
		if _flat_dist(kamaz_node.position, _waypoints[_wp_idx]) < reach_dist:
			print("[DIAG][M3] KamAZ reached wp[%d]=%s state=%s pos=%s (r=%.1f)" % [_wp_idx, str(_waypoints[_wp_idx]), state, str(kamaz_node.position), reach_dist])
			_wp_idx += 1
			_stuck_anchor = kamaz_node.position
			_stuck_timer = 0.0
			_wp_timer = 0.0
			_stuck_retries = 0
			_reverse_timer = 0.0
		else:
			break

	if _wp_idx >= _waypoints.size():
		if is_arrive:
			_start_boarding("arrived")
		else:
			if kamaz_node.position.x <= EXIT_X_THRESHOLD:
				_complete_evacuation()
			else:
				_waypoints.append(EXIT_POS)
		return

	var goal: Vector3 = _waypoints[_wp_idx]
	_wp_timer += dt

	# Anti-stuck progress tracking (bounded retries, physical reverse+steer recovery)
	if _flat_dist(kamaz_node.position, _stuck_anchor) > STUCK_PROGRESS_DIST:
		_stuck_anchor = kamaz_node.position
		_stuck_timer = 0.0
		if _reverse_timer <= 0.0 and is_route_blocked:
			is_route_blocked = false
	else:
		_stuck_timer += dt
	var wp_timed_out := _wp_timer > 28.0
	if wp_timed_out or (_stuck_timer >= STUCK_TIMEOUT_SEC and _reverse_timer <= 0.0):
		_stuck_retries += 1
		_avoid_side = -_avoid_side
		_reverse_timer = REVERSE_DURATION_SEC
		_stuck_timer = 0.0
		_wp_timer = 0.0
		_stuck_anchor = kamaz_node.position
		push_warning("[DIAG][M3] KamAZ stuck retry=%d/%d state=%s wp=%d/%d pos=%s goal=%s side=%.0f timeout=%s" % [_stuck_retries, MAX_STUCK_RETRIES, state, _wp_idx, _waypoints.size(), str(kamaz_node.position), str(goal), _avoid_side, str(wp_timed_out)])
		if wp_timed_out or _stuck_retries >= MAX_STUCK_RETRIES:
			if _wp_idx < _waypoints.size() - 1 and _flat_dist(kamaz_node.position, goal) < 16.0:
				push_warning("[DIAG][M3] Advancing past blocked/timed-out intermediate wp[%d]=%s" % [_wp_idx, str(goal)])
				_wp_idx += 1
				_stuck_retries = 0
				_reverse_timer = 0.0
				_wp_timer = 0.0
				return
			elif is_arrive and _flat_dist(kamaz_node.position, pickup_pos) <= PICKUP_EARLY_BOARD_DIST:
				_start_boarding("stuck_near_pickup")
				return
			else:
				_enter_blocked_state(state)
				return

	_drive_kamaz_step(goal, dt, spd, player, world_physics)

func _tick_boarding(dt: float) -> void:
	_timer += dt
	var all_resolved := true
	for v in vips:
		if bool(v["boarded"]) or bool(v.get("invalid", false)):
			continue
		var n: Node3D = v.get("node", null) as Node3D
		if n == null or not is_instance_valid(n):
			v["invalid"] = true
			push_warning("[DIAG][M3] VIP node became invalid during boarding")
			continue
		all_resolved = false
		var d := kamaz_node.position - n.position
		d.y = 0.0
		var dist := d.length()
		if dist < BOARDING_RADIUS:
			v["boarded"] = true
			boarded_count += 1
			n.visible = false
		elif dist > 0.0001:
			n.position += (d / dist) * minf(dist, BOARDING_SPEED * dt)
			n.rotation.y = atan2(-d.x, -d.z)

	if all_resolved or _timer >= BOARDING_TIMEOUT_SEC:
		var reason := "all_resolved" if all_resolved else "timeout"
		if boarded_count == 0:
			if not all_resolved and _boarding_retries < MAX_BOARDING_RETRIES:
				_boarding_retries += 1
				_timer = 0.0
				push_warning("[DIAG][M3] Boarding timeout with 0/%d VIPs; retry=%d/%d" % [vips.size(), _boarding_retries, MAX_BOARDING_RETRIES])
				return
			push_error("[DIAG][M3] Boarding failed with 0/%d surviving VIPs (reason=%s)" % [vips.size(), reason])
			state = "failed"
			is_route_blocked = false
			return
		_waypoints = _build_depart_waypoints()
		_wp_idx = 0
		_reset_motion_guards()
		_transit_timer = 0.0
		_transit_warned = false
		_blocked_cycles = 0
		_blocked_prev_state = ""
		is_route_blocked = false
		state = "departing"
		_timer = 0.0
		print("[DIAG][M3] boarding->departing boarded=%d/%d reason=%s pos=%s wp=%s" % [boarded_count, vips.size(), reason, str(kamaz_node.position), str(_waypoints)])

func _tick_blocked(dt: float, player: Node, world_physics: Node) -> void:
	_blocked_cooldown_timer -= dt
	if _blocked_cooldown_timer > 0.0:
		return
	if _blocked_prev_state.is_empty():
		state = "failed"
		return
	var goal: Vector3 = _waypoints[mini(_wp_idx, _waypoints.size() - 1)] if not _waypoints.is_empty() else (pickup_pos + PICKUP_STOP_OFFSET)
	var d := goal - kamaz_node.position
	d.y = 0.0
	var want_yaw := atan2(-d.x, -d.z) if d.length_squared() > 0.01 else kamaz_yaw
	var player_pos := _get_player_pos(player)
	var player_r := _get_player_radius(player)
	var can_move := _is_path_clear(kamaz_node.position, want_yaw, SHORT_LOOKAHEAD_DIST, PROBE_RADIUS, world_physics, player_pos, player_r)
	if not can_move:
		can_move = _find_clear_yaw(want_yaw, SHORT_LOOKAHEAD_DIST, PROBE_RADIUS, world_physics, player_pos, player_r) != want_yaw
	if _blocked_cycles >= MAX_BLOCKED_CYCLES:
		push_error("[DIAG][M3] KamAZ permanently blocked in state=%s cycles=%d/%d can_move=%s pos=%s" % [_blocked_prev_state, _blocked_cycles, MAX_BLOCKED_CYCLES, str(can_move), str(kamaz_node.position)])
		_blocked_prev_state = ""
		is_route_blocked = false
		state = "failed"
		return
	if can_move:
		_blocked_cycles += 1
		state = _blocked_prev_state
		_blocked_prev_state = ""
		_reset_motion_guards()
		is_route_blocked = false
		print("[DIAG][M3] Resuming from blocked state->%s cycle=%d/%d pos=%s" % [state, _blocked_cycles, MAX_BLOCKED_CYCLES, str(kamaz_node.position)])
	else:
		_blocked_cycles += 1
		_blocked_cooldown_timer = BLOCKED_COOLDOWN_SEC
		push_warning("[DIAG][M3] KamAZ still blocked in state=%s cycle=%d/%d pos=%s" % [_blocked_prev_state, _blocked_cycles, MAX_BLOCKED_CYCLES, str(kamaz_node.position)])

func _enter_blocked_state(prev: String) -> void:
	_blocked_prev_state = prev
	state = "blocked"
	is_route_blocked = true
	_blocked_cooldown_timer = BLOCKED_COOLDOWN_SEC
	_reverse_timer = 0.0
	_stuck_timer = 0.0
	_stuck_retries = 0
	push_warning("[DIAG][M3] KamAZ blocked in state=%s cycle=%d/%d pos=%s" % [prev, _blocked_cycles, MAX_BLOCKED_CYCLES, str(kamaz_node.position)])

func _start_boarding(reason: String) -> void:
	state = "boarding"
	_timer = 0.0
	_boarding_retries = 0
	is_route_blocked = false
	_reverse_timer = 0.0
	print("[DIAG][M3] convoy_arriving->boarding reason=%s pos=%s pickup=%s" % [reason, str(kamaz_node.position), str(pickup_pos)])

func _complete_evacuation() -> void:
	if boarded_count <= 0:
		push_error("[DIAG][M3] Blocked false evacuation completion with boarded_count=0")
		state = "failed"
		is_route_blocked = false
		return
	kamaz_node.visible = false
	state = "done"
	is_route_blocked = false
	print("[DIAG][M3] departing->done boarded=%d/%d pos=%s" % [boarded_count, vips.size(), str(kamaz_node.position)])
	factory_rescued.emit()

func _drive_kamaz_step(goal: Vector3, dt: float, spd: float, player: Node, world_physics: Node) -> void:
	var d := goal - kamaz_node.position
	d.y = 0.0
	var dist := d.length()
	if dist < 0.05:
		return

	var player_pos := _get_player_pos(player)
	var player_r := _get_player_radius(player)
	var move_step := 0.0
	var next_p := kamaz_node.position

	if _reverse_timer > 0.0:
		_reverse_timer = maxf(0.0, _reverse_timer - dt)
		kamaz_yaw = wrapf(kamaz_yaw + _avoid_side * 1.9 * dt, -PI, PI)
		var rev_fwd := Vector3(-sin(kamaz_yaw), 0.0, -cos(kamaz_yaw))
		move_step = -(spd * 0.45 * dt)
		next_p = kamaz_node.position + rev_fwd * move_step
	else:
		var base_yaw := atan2(-d.x, -d.z)
		var look := minf(dist, LOOKAHEAD_DIST)
		var chosen_yaw := base_yaw
		if not _is_path_clear(kamaz_node.position, base_yaw, look, PROBE_RADIUS, world_physics, player_pos, player_r):
			chosen_yaw = _find_clear_yaw(base_yaw, look, PROBE_RADIUS, world_physics, player_pos, player_r)
		var diff := wrapf(chosen_yaw - kamaz_yaw, -PI, PI)
		kamaz_yaw = wrapf(kamaz_yaw + clampf(diff, -TURN_RATE * dt, TURN_RATE * dt), -PI, PI)
		var fwd := Vector3(-sin(kamaz_yaw), 0.0, -cos(kamaz_yaw))
		move_step = minf(dist, spd * dt)
		next_p = kamaz_node.position + fwd * move_step

	if world_physics != null and world_physics.has_method("resolve_obb"):
		var obb: Dictionary = world_physics.resolve_obb(next_p, kamaz_yaw, KAMAZ_HALF_W, KAMAZ_HALF_L, player_pos, player_r)
		next_p = obb["pos"]
	next_p.x = clampf(next_p.x, Cfg.MAP_MIN_X + KAMAZ_HALF_W, Cfg.MAP_MAX_X - KAMAZ_HALF_W)
	next_p.z = clampf(next_p.z, Cfg.MAP_MIN_Z + KAMAZ_HALF_W, Cfg.MAP_MAX_Z - KAMAZ_HALF_W)

	var actual_disp := _flat_dist(next_p, kamaz_node.position)
	kamaz_node.position = next_p
	kamaz_node.rotation.y = kamaz_yaw
	if actual_disp > 0.001:
		var wheel_sign := -1.0 if move_step >= 0.0 else 1.0
		var spin := wheel_sign * (actual_disp / WHEEL_RADIUS)
		for w in kamaz_refs.get("wheels", []):
			if w != null and is_instance_valid(w):
				(w as Node3D).rotation.x += spin

func _find_clear_yaw(base_yaw: float, look: float, radius: float, world_physics: Node, player_pos: Vector3, player_r: float) -> float:
	var angles_wide: Array[float] = [22.0, 45.0, 70.0, 95.0]
	for deg in angles_wide:
		for s in [_avoid_side, -_avoid_side]:
			var cand := wrapf(base_yaw + deg_to_rad(deg * s), -PI, PI)
			if _is_path_clear(kamaz_node.position, cand, look, radius, world_physics, player_pos, player_r):
				return cand
	var angles_short: Array[float] = [35.0, 65.0, 95.0, 120.0]
	for deg in angles_short:
		for s in [_avoid_side, -_avoid_side]:
			var cand := wrapf(base_yaw + deg_to_rad(deg * s), -PI, PI)
			if _is_path_clear(kamaz_node.position, cand, SHORT_LOOKAHEAD_DIST, radius - 0.05, world_physics, player_pos, player_r):
				return cand
	return base_yaw

func _is_path_clear(origin: Vector3, yaw: float, dist_check: float, radius: float, world_physics: Node, player_pos: Vector3, player_r: float) -> bool:
	var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var steps := 3
	for i in range(1, steps + 1):
		var d := dist_check * (float(i) / float(steps))
		var probe := origin + fwd * d
		if probe.x < Cfg.MAP_MIN_X + radius or probe.x > Cfg.MAP_MAX_X - radius or probe.z < Cfg.MAP_MIN_Z + radius or probe.z > Cfg.MAP_MAX_Z - radius:
			return false
		if world_physics != null and world_physics.has_method("resolve_circle"):
			var res: Dictionary = world_physics.resolve_circle(probe, radius, 0.0, false)
			if bool(res.get("hit", false)):
				return false
		if player_r > 0.0:
			var dx := probe.x - player_pos.x
			var dz := probe.z - player_pos.z
			var md := radius + player_r
			if dx * dx + dz * dz < md * md:
				return false
	return true

func _build_arrive_waypoints() -> Array[Vector3]:
	var stop_pos := Vector3(pickup_pos.x, 0.0, pickup_pos.z + PICKUP_STOP_OFFSET.z)
	var turn_x := pickup_pos.x + TURN_X_OFFSET
	return [
		Vector3(turn_x, 0.0, 0.0),
		Vector3(turn_x, 0.0, stop_pos.z),
		stop_pos,
	]

func _build_depart_waypoints() -> Array[Vector3]:
	var stop_pos := Vector3(pickup_pos.x, 0.0, pickup_pos.z + PICKUP_STOP_OFFSET.z)
	var turn_x := pickup_pos.x + TURN_X_OFFSET
	var pts: Array[Vector3] = []
	if kamaz_node != null and is_instance_valid(kamaz_node):
		if kamaz_node.position.z < -8.0 and absf(kamaz_node.position.x - turn_x) > 3.0:
			pts.append(Vector3(turn_x, 0.0, stop_pos.z))
	pts.append(Vector3(turn_x, 0.0, 0.0))
	pts.append(EXIT_POS)
	return pts

func _reset_motion_guards() -> void:
	_stuck_anchor = kamaz_node.position if (kamaz_node != null and is_instance_valid(kamaz_node)) else SPAWN_POS
	_stuck_timer = 0.0
	_wp_timer = 0.0
	_stuck_retries = 0
	_reverse_timer = 0.0

static func _get_player_pos(player: Node) -> Vector3:
	if player != null and is_instance_valid(player):
		return (player as Node3D).position
	return Vector3(9999.0, 0.0, 9999.0)

static func _get_player_radius(player: Node) -> float:
	if player != null and is_instance_valid(player) and player.has_method("get_hull_radius"):
		return float(player.get_hull_radius())
	return 0.0

static func _flat_dist(a: Vector3, b: Vector3) -> float:
	var dx := a.x - b.x
	var dz := a.z - b.z
	return sqrt(dx * dx + dz * dz)

static func _box(sz: Vector3, mat: Material) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = sz
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = mat
	return mi
