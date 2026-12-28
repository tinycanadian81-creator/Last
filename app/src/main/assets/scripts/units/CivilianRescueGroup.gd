extends Node3D
class_name CivilianRescueGroup

signal evacuated()

const Cfg := preload("res://scripts/core/GameConfig.gd")

const CIV_MODEL_PATHS := [
	"res://models/civilians/man_casual.gltf",
	"res://models/civilians/woman_casual.gltf",
	"res://models/civilians/man_hoodie.gltf",
	"res://models/civilians/woman_worker.gltf",
]
const UAL_PATH := "res://models/animations/ual1_standard.glb"
const CIV_IDLE_CLIPS := ["Idle", "Wave", "idle"]
const CIV_WALK_CLIPS := ["Jog_Fwd", "Walk", "Run", "Jog", "walk", "run"]

const SPAWN_POS := Vector3(-395.0, 0.0, 0.0)
const STANDBY_POS := Vector3(-435.0, 0.0, 0.0)
const EXIT_POS := Vector3(-435.0, 0.0, 0.0)
const EXIT_X_THRESHOLD := -420.0
const ARRIVE_STOP_Z := -5.5
const ARRIVE_TURN_X_OFFSET := -14.0

# Exact Ural4320Builder.gd geometry & local axes:
# Forward = local -Z, Rear = local +Z, Right = local +X
# Bumper front = -3.42, Bed rear = +3.705
# Tailgate hinge = (0.0, 1.06, 3.70), mesh = (2.34, 0.54, 0.10) centered at (0.0, 0.27, 0.0)
# Outer wheels half-width = 1.28 (chassis collision half-width = 1.35, half-length = 3.40)
const TRUCK_HALF_W := 1.35
const TRUCK_HALF_L := 3.40
const WHEEL_RADIUS := 0.60
const TAILGATE_LOCAL_POS := Vector3(0.0, 1.06, 3.70)
const TAILGATE_HEIGHT := 0.54
const TAILGATE_THICKNESS := 0.10
const TAILGATE_OPEN_DEG_X := 85.0 # Positive X rotation swings +Y outward toward +Z (rear)
const FRONT_LOCAL_Z := -3.45

const ARRIVE_SPEED := 13.5
const DEPART_SPEED := 14.5
const TURN_RATE := 2.4
const WP_REACH_DIST := 2.6
const INTERMEDIATE_WP_REACH_DIST := 4.2
const DEPART_WP_REACH_DIST := 4.5

const LOOKAHEAD_DIST := 6.5
const SHORT_LOOKAHEAD_DIST := 3.2
const PROBE_RADIUS := 1.48
const TURN_PROBE_RADIUS := 1.62
const STEER_RESCAN_INTERVAL_SEC := 0.20
const STUCK_PROGRESS_DIST := 0.70
const STUCK_TIMEOUT_SEC := 1.20
const REVERSE_DURATION_SEC := 0.85
const DETOUR_RETRY_THRESHOLD := 2
const MAX_STUCK_RETRIES := 4
const YIELD_RECHECK_SEC := 2.50
const MAX_TRANSIT_SEC := 75.0

const CIV_SPEED := 4.2
const CIV_RADIUS := 0.35
const CIV_FLANK_X := 2.35
const CIV_FRONT_CLEAR_Z := FRONT_LOCAL_Z - 0.65
const CIV_REAR_TIP_MARGIN := 0.05
const CIV_REAR_ENTRY_CLEARANCE := 0.48 # Open tailgate tip (4.242) + 0.48 = 4.722 (> CIV_RADIUS)
const CIV_REAR_STAGE_CLEARANCE := 1.18 # Open tailgate tip (4.242) + 1.18 = 5.422
const CIV_REAR_CLEAR_OFFSET := 0.45 # Rear lane behind open tailgate tip (4.692)
const CIV_BOARD_DIST := 0.65
const CIV_BOARD_MAX_ABS_X := 1.15
const CIV_STUCK_SEC := 1.40

static var _civ_scenes: Dictionary = {}
static var _ual_libs: Dictionary = {}
static var _ual_loaded: bool = false

var state: String = "waiting" # waiting | truck_arriving | boarding | departing | done | failed
var truck_refs: Dictionary = {}
var truck_node: Node3D = null
var truck_yaw: float = 0.0
var civilians: Array[Dictionary] = []
var evac_point: Vector3 = Vector3(-272.0, 0.0, -12.5)
var boarded_count: int = 0

var _timer: float = 0.0
var _transit_timer: float = 0.0
var _waypoints: Array[Vector3] = []
var _wp_idx: int = 0
var _primary_stop_pos: Vector3 = Vector3(-272.0, 0.0, ARRIVE_STOP_Z)
var _best_goal_dist: float = INF
var _stuck_timer: float = 0.0
var _stuck_retries: int = 0
var _reverse_timer: float = 0.0
var _avoid_side: float = 1.0
var _detour_active: bool = false
var _was_stuck: bool = false
var _yield_waiting: bool = false
var _yield_recheck_timer: float = 0.0
var _yield_log_emitted: bool = false
var _rear_block_log_emitted: bool = false
var _no_path_scan_timer: float = 0.0
var _cached_steer_yaw: float = 0.0
var _cached_steer_found: bool = true
var _zero_civ_error_logged: bool = false
var _evac_emitted: bool = false

func setup(p_evac_point: Vector3) -> void:
	clear_group()
	evac_point = p_evac_point
	_primary_stop_pos = Vector3(evac_point.x, 0.0, ARRIVE_STOP_Z)
	_ensure_ual_libs()
	var coats := [
		Color(0.22, 0.36, 0.56), Color(0.62, 0.24, 0.22), Color(0.28, 0.42, 0.28),
		Color(0.45, 0.36, 0.24), Color(0.32, 0.32, 0.38), Color(0.55, 0.44, 0.20),
	]
	var m_skin := StandardMaterial3D.new(); m_skin.albedo_color = Color(0.86, 0.70, 0.58)
	var m_pants := StandardMaterial3D.new(); m_pants.albedo_color = Color(0.18, 0.20, 0.24)

	for i in 6:
		var n := Node3D.new()
		var row := float(floori(float(i) / 3.0))
		var off := Vector3(-4.0 + float(i % 3) * 2.4, 0.0, -1.5 + row * 2.2)
		n.position = evac_point + off
		add_child(n)
		var vis := _attach_civilian_visual(n, i, coats, m_skin, m_pants)
		civilians.append({
			"node": n,
			"ap": vis["ap"],
			"is_3d": bool(vis["is_3d"]),
			"boarded": false,
			"invalid": false,
			"phase": float(i) * 0.9,
			"side": 0.0,
			"stuck_anchor": n.position,
			"stuck_timer": 0.0,
			"rear_warned": false,
		})

	truck_refs = Ural4320Builder.build()
	var built_root := truck_refs.get("root", null) as Node3D
	if built_root == null or not is_instance_valid(built_root):
		push_error("[DIAG][M2] CivilianRescueGroup.setup: Ural4320Builder returned invalid root")
		truck_refs.clear()
		truck_node = null
		state = "waiting"
		return
	truck_node = built_root
	truck_node.position = STANDBY_POS
	truck_yaw = -PI * 0.5
	truck_node.rotation.y = truck_yaw
	truck_node.visible = false
	add_child(truck_node)
	_set_tailgate_open(false)
	state = "waiting"

static func _ensure_ual_libs() -> void:
	if _ual_loaded:
		return
	_ual_loaded = true
	if not ResourceLoader.exists(UAL_PATH):
		return
	var lib_scene: PackedScene = load(UAL_PATH)
	if lib_scene == null:
		return
	var lib_inst := lib_scene.instantiate()
	if lib_inst == null:
		return
	var lib_ap := lib_inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if lib_ap != null:
		for lib_name in lib_ap.get_animation_library_list():
			var lib := lib_ap.get_animation_library(lib_name)
			if lib != null:
				_ual_libs[lib_name] = lib
	lib_inst.free()

func _attach_civilian_visual(parent: Node3D, idx: int, coats: Array, m_skin: Material, m_pants: Material) -> Dictionary:
	var path: String = CIV_MODEL_PATHS[idx % CIV_MODEL_PATHS.size()]
	if not _civ_scenes.has(path):
		_civ_scenes[path] = load(path) if ResourceLoader.exists(path) else null
	var scene: PackedScene = _civ_scenes[path]
	if scene != null:
		var inst := scene.instantiate() as Node3D
		if inst != null:
			parent.add_child(inst)
			var ap := inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
			if ap == null:
				ap = AnimationPlayer.new()
				inst.add_child(ap)
			for lib_name in _ual_libs.keys():
				if not ap.has_animation_library(lib_name):
					ap.add_animation_library(lib_name, _ual_libs[lib_name])
			_play_civ_clip(ap, CIV_IDLE_CLIPS)
			return {"ap": ap, "is_3d": true}

	# Fallback procedural civilian if GLTF model is missing
	var mc := StandardMaterial3D.new()
	mc.albedo_color = coats[idx % coats.size()]
	for lx in [-0.10, 0.10]:
		var leg := _box(Vector3(0.13, 0.68, 0.14), m_pants)
		leg.position = Vector3(lx, 0.34, 0.0)
		parent.add_child(leg)
	var torso := _box(Vector3(0.40, 0.56, 0.24), mc)
	torso.position = Vector3(0.0, 0.96, 0.0)
	parent.add_child(torso)
	var head := _box(Vector3(0.21, 0.22, 0.21), m_skin)
	head.position = Vector3(0.0, 1.36, 0.0)
	parent.add_child(head)
	return {"ap": null, "is_3d": false}

static func _play_civ_clip(ap: AnimationPlayer, clips: Array) -> void:
	if ap == null or not is_instance_valid(ap):
		return
	for clip_var in clips:
		var clip := String(clip_var)
		if ap.has_animation(clip):
			if ap.current_animation != clip:
				ap.play(clip)
			return

func clear_group() -> void:
	for ch in get_children():
		remove_child(ch)
		ch.queue_free()
	civilians.clear()
	truck_refs.clear()
	truck_node = null
	truck_yaw = 0.0
	boarded_count = 0
	state = "waiting"
	_timer = 0.0
	_transit_timer = 0.0
	_waypoints.clear()
	_wp_idx = 0
	_primary_stop_pos = Vector3(evac_point.x, 0.0, ARRIVE_STOP_Z)
	_best_goal_dist = INF
	_stuck_timer = 0.0
	_stuck_retries = 0
	_reverse_timer = 0.0
	_avoid_side = 1.0
	_detour_active = false
	_was_stuck = false
	_yield_waiting = false
	_yield_recheck_timer = 0.0
	_yield_log_emitted = false
	_rear_block_log_emitted = false
	_no_path_scan_timer = 0.0
	_cached_steer_yaw = 0.0
	_cached_steer_found = true
	_zero_civ_error_logged = false
	_evac_emitted = false

func get_boarded_count() -> int:
	return boarded_count

func get_total_civilians() -> int:
	return civilians.size()

func call_ural_evac() -> void:
	if state != "waiting":
		return
	if truck_node == null or not is_instance_valid(truck_node):
		push_error("[DIAG][M2] CivilianRescueGroup.call_ural_evac: truck_node invalid (state=%s)" % state)
		_set_state("failed", "invalid_truck_on_call")
		return
	truck_node.position = SPAWN_POS
	truck_yaw = -PI * 0.5
	truck_node.rotation.y = truck_yaw
	truck_node.visible = true
	_set_tailgate_open(false)
	_primary_stop_pos = Vector3(evac_point.x, 0.0, ARRIVE_STOP_Z)
	_waypoints = [
		Vector3(evac_point.x + ARRIVE_TURN_X_OFFSET, 0.0, 0.0),
		_primary_stop_pos,
	]
	_wp_idx = 0
	_detour_active = false
	_reset_motion_guards(_waypoints[0])
	_zero_civ_error_logged = false
	_rear_block_log_emitted = false
	_evac_emitted = false
	_timer = 0.0
	_transit_timer = 0.0
	_set_state("truck_arriving", "call_ural_evac")

func tick(dt: float, t: float, player: Node, world_physics: Node) -> void:
	if dt <= 0.0 or state == "done" or state == "failed":
		return

	if state == "waiting":
		if civilians.is_empty():
			return
		for c in civilians:
			var n: Node3D = c.get("node", null) as Node3D
			if n != null and is_instance_valid(n) and not bool(c.get("is_3d", false)):
				n.position.y = absf(sin(t * 2.5 + float(c["phase"]))) * 0.04
		return

	if truck_node == null or not is_instance_valid(truck_node):
		push_error("[DIAG][M2] CivilianRescueGroup.tick: truck_node lost in state=%s" % state)
		truck_refs.clear()
		_waypoints.clear()
		_reverse_timer = 0.0
		_stuck_timer = 0.0
		_yield_waiting = false
		_set_state("failed", "truck_node_lost")
		return

	var valid_player: Node = player if (player != null and is_instance_valid(player)) else null
	var valid_physics: Node = world_physics if (world_physics != null and is_instance_valid(world_physics)) else null

	if state == "truck_arriving" or state == "departing":
		_transit_timer += dt
		if _transit_timer > MAX_TRANSIT_SEC:
			push_error("[DIAG][M2] Ural transit timeout state=%s pos=%s" % [state, str(truck_node.position)])
			if state == "departing" and boarded_count > 0:
				_complete_evacuation()
			else:
				_set_state("failed", "transit_timeout")
			return
	if state == "truck_arriving":
		_tick_arriving(dt, valid_player, valid_physics)
	elif state == "boarding":
		_tick_boarding(dt, t, valid_player, valid_physics)
	elif state == "departing":
		_tick_departing(dt, valid_player, valid_physics)

func _tick_arriving(dt: float, player: Node, world_physics: Node) -> void:
	if _waypoints.is_empty():
		_waypoints = [
			Vector3(evac_point.x + ARRIVE_TURN_X_OFFSET, 0.0, 0.0),
			_primary_stop_pos,
		]
		_wp_idx = 0
		_reset_motion_guards(_waypoints[0])

	var player_pos := _get_player_pos(player)
	var player_r := _get_player_radius(player)
	var final_idx := _waypoints.size() - 1

	if _wp_idx >= final_idx and not _yield_waiting:
		var cur_stop := _waypoints[final_idx]
		var cur_ok := _is_stop_accessible_for_boarding(cur_stop, -PI * 0.5, world_physics, player_pos, player_r, true)
		if not cur_ok:
			cur_ok = _is_stop_accessible_for_boarding(cur_stop, truck_yaw, world_physics, player_pos, player_r, true)
		if not cur_ok:
			var sel := _select_clear_stop_pos(_primary_stop_pos, truck_yaw, world_physics, player_pos, player_r)
			if bool(sel["found"]):
				var alt_stop: Vector3 = sel["pos"]
				if _flat_dist(alt_stop, cur_stop) > 0.35:
					_waypoints[final_idx] = alt_stop
					_best_goal_dist = _flat_dist(truck_node.position, alt_stop)
					_stuck_timer = 0.0
					_rear_block_log_emitted = false

	if not _yield_waiting:
		while _wp_idx < _waypoints.size():
			var reach_dist := INTERMEDIATE_WP_REACH_DIST if _wp_idx < _waypoints.size() - 1 else WP_REACH_DIST
			if _flat_dist(truck_node.position, _waypoints[_wp_idx]) < reach_dist:
				if _wp_idx == _waypoints.size() - 1:
					if not _is_stop_accessible_for_boarding(truck_node.position, truck_yaw, world_physics, player_pos, player_r, false):
						var sel := _select_clear_stop_pos(_primary_stop_pos, truck_yaw, world_physics, player_pos, player_r)
						if bool(sel["found"]) and _flat_dist(sel["pos"] as Vector3, truck_node.position) > 1.0:
							_waypoints[_wp_idx] = sel["pos"] as Vector3
							_best_goal_dist = _flat_dist(truck_node.position, _waypoints[_wp_idx])
							_stuck_timer = 0.0
							_rear_block_log_emitted = false
							_yield_waiting = false
							break
						if not _rear_block_log_emitted:
							_rear_block_log_emitted = true
							push_warning("[DIAG][M2] rear_approach_blocked pos=%s yaw=%.1f" % [str(truck_node.position), rad_to_deg(truck_yaw)])
						_enter_yield_wait("rear_approach_blocked")
						return
				if _was_stuck:
					print("[DIAG][M2] recovered state=%s pos=%s wp=%d/%d" % [state, str(truck_node.position), _wp_idx, _waypoints.size()])
					_was_stuck = false
				_wp_idx += 1
				_detour_active = false
				if _wp_idx < _waypoints.size():
					_reset_motion_guards(_waypoints[_wp_idx])
				else:
					_reset_motion_guards(truck_node.position)
			else:
				break

	if _wp_idx >= _waypoints.size():
		_set_tailgate_open(true)
		_timer = 0.0
		_transit_timer = 0.0
		_zero_civ_error_logged = false
		_rear_block_log_emitted = false
		_reset_motion_guards(truck_node.position)
		_set_state("boarding", "arrived_at_stop")
		return

	_drive_with_recovery(_waypoints[_wp_idx], dt, ARRIVE_SPEED, player, world_physics, true)

func _tick_boarding(dt: float, t: float, player: Node, world_physics: Node) -> void:
	_timer += dt
	var tg_local := _get_tailgate_local_pos()
	var open_tip_z := _get_tailgate_open_tip_local_z(tg_local.z)
	var rear_clear_z := open_tip_z + CIV_REAR_CLEAR_OFFSET
	var rear_entry := _truck_local_to_group(Vector3(tg_local.x, 0.0, open_tip_z + CIV_REAR_ENTRY_CLEARANCE))
	var rear_staging := _truck_local_to_group(Vector3(tg_local.x, 0.0, open_tip_z + CIV_REAR_STAGE_CLEARANCE))
	var player_pos := _get_player_pos(player)
	var player_r := _get_player_radius(player)

	var remaining_valid := 0
	for i in civilians.size():
		var c: Dictionary = civilians[i]
		if bool(c["boarded"]) or bool(c.get("invalid", false)):
			continue
		var n: Node3D = c.get("node", null) as Node3D
		if n == null or not is_instance_valid(n):
			c["invalid"] = true
			push_warning("[DIAG][M2] civilian_invalid idx=%d during boarding" % i)
			continue
		remaining_valid += 1

		var local_c := _group_to_truck_local(n.position)
		var side := float(c.get("side", 0.0))
		if side == 0.0:
			side = _choose_clear_side(local_c.x, tg_local.z, open_tip_z, world_physics, player_pos, player_r)
			c["side"] = side

		var behind_open_tailgate := local_c.z >= (open_tip_z + CIV_REAR_TIP_MARGIN)
		var aligned_x := absf(local_c.x - tg_local.x) <= CIV_BOARD_MAX_ABS_X
		if behind_open_tailgate and aligned_x and _flat_dist(n.position, rear_entry) < CIV_BOARD_DIST:
			c["boarded"] = true
			boarded_count += 1
			n.visible = false
			remaining_valid -= 1
			print("[DIAG][M2] civilian_boarded idx=%d boarded=%d/%d local=(%.2f,%.2f)" % [i, boarded_count, civilians.size(), local_c.x, local_c.z])
			continue

		var target := _compute_civilian_target(local_c, side, tg_local.x, rear_clear_z, rear_staging, rear_entry)
		_move_civilian_step(c, n, target, dt, t, side, open_tip_z, world_physics, player_pos, player_r)

		var anchor: Vector3 = c.get("stuck_anchor", n.position)
		if _flat_dist(n.position, anchor) > 0.35:
			c["stuck_anchor"] = n.position
			c["stuck_timer"] = 0.0
			c["rear_warned"] = false
		else:
			var st := float(c.get("stuck_timer", 0.0)) + dt
			c["stuck_timer"] = st
			if st >= CIV_STUCK_SEC:
				c["stuck_timer"] = 0.0
				c["stuck_anchor"] = n.position
				if local_c.z < rear_clear_z:
					c["side"] = -side
				elif not bool(c.get("rear_warned", false)):
					c["rear_warned"] = true
					push_warning("[DIAG][M2] civilian_rear_blocked idx=%d local=(%.2f,%.2f)" % [i, local_c.x, local_c.z])

	if remaining_valid == 0:
		if boarded_count <= 0:
			if not _zero_civ_error_logged:
				_zero_civ_error_logged = true
				push_error("[DIAG][M2] boarding halted: 0/%d valid civilians boarded" % civilians.size())
			_set_state("failed", "zero_civilians_boarded")
			return
		_set_tailgate_open(false)
		_waypoints = _build_depart_waypoints()
		_wp_idx = 0
		_detour_active = false
		_reset_motion_guards(_waypoints[0])
		_timer = 0.0
		_transit_timer = 0.0
		_set_state("departing", "all_valid_boarded")

func _compute_civilian_target(local_c: Vector3, side: float, tg_x: float, rear_clear_z: float, rear_staging: Vector3, rear_entry: Vector3) -> Vector3:
	if local_c.z < rear_clear_z:
		var on_target_side := (local_c.x * side) >= 0.0
		if not on_target_side and absf(local_c.x) >= 0.20 and local_c.z > CIV_FRONT_CLEAR_Z + 0.15:
			var cur_side := 1.0 if local_c.x >= 0.0 else -1.0
			var safe_x := cur_side * maxf(absf(local_c.x), CIV_FLANK_X)
			return _truck_local_to_group(Vector3(safe_x, 0.0, CIV_FRONT_CLEAR_Z))
		if local_c.z <= CIV_FRONT_CLEAR_Z + 0.15 and (not on_target_side or absf(local_c.x) < CIV_FLANK_X - 0.25):
			return _truck_local_to_group(Vector3(side * CIV_FLANK_X, 0.0, minf(local_c.z, CIV_FRONT_CLEAR_Z)))
		if absf(local_c.x) < CIV_FLANK_X - 0.25:
			return _truck_local_to_group(Vector3(side * CIV_FLANK_X, 0.0, local_c.z))
		return _truck_local_to_group(Vector3(side * CIV_FLANK_X, 0.0, rear_clear_z + 0.65))

	if absf(local_c.x - tg_x) > 0.75:
		return rear_staging
	return rear_entry

func _tick_departing(dt: float, player: Node, world_physics: Node) -> void:
	if truck_node.position.x <= EXIT_X_THRESHOLD:
		_complete_evacuation()
		return
	if _waypoints.is_empty():
		_waypoints = _build_depart_waypoints()
		_wp_idx = 0
		_reset_motion_guards(_waypoints[0])

	while _wp_idx < _waypoints.size() - 1:
		if _flat_dist(truck_node.position, _waypoints[_wp_idx]) < DEPART_WP_REACH_DIST:
			if _was_stuck:
				print("[DIAG][M2] recovered state=%s pos=%s wp=%d/%d" % [state, str(truck_node.position), _wp_idx, _waypoints.size()])
				_was_stuck = false
			_wp_idx += 1
			_detour_active = false
			_reset_motion_guards(_waypoints[_wp_idx])
		else:
			break

	var goal := _waypoints[_wp_idx]
	if _wp_idx == _waypoints.size() - 1 and _flat_dist(truck_node.position, goal) < WP_REACH_DIST:
		if truck_node.position.x <= EXIT_X_THRESHOLD:
			_complete_evacuation()
			return
		_waypoints.append(EXIT_POS)
		_wp_idx += 1
		goal = EXIT_POS
		_reset_motion_guards(goal)

	_drive_with_recovery(goal, dt, DEPART_SPEED, player, world_physics, false)

func _drive_with_recovery(goal: Vector3, dt: float, spd: float, player: Node, world_physics: Node, is_arrive: bool) -> void:
	var player_pos := _get_player_pos(player)
	var player_r := _get_player_radius(player)
	var dist_to_goal := _flat_dist(truck_node.position, goal)

	if _yield_waiting:
		_yield_recheck_timer -= dt
		if _yield_recheck_timer <= 0.0:
			_yield_recheck_timer = YIELD_RECHECK_SEC
			_try_resume_from_yield(is_arrive, goal, world_physics, player_pos, player_r)
		return

	if _reverse_timer > 0.0:
		_move_truck_step(goal, dt, spd, world_physics, player_pos, player_r)
		return

	if dist_to_goal < _best_goal_dist - STUCK_PROGRESS_DIST:
		_best_goal_dist = dist_to_goal
		_stuck_timer = 0.0
		if _was_stuck:
			_was_stuck = false
			_stuck_retries = 0
			print("[DIAG][M2] recovered state=%s pos=%s wp=%d/%d" % [state, str(truck_node.position), _wp_idx, _waypoints.size()])
	else:
		_stuck_timer += dt

	if _stuck_timer >= STUCK_TIMEOUT_SEC:
		_stuck_retries += 1
		_avoid_side = -_avoid_side
		_stuck_timer = 0.0
		_no_path_scan_timer = 0.0
		_cached_steer_found = true
		if _stuck_retries > MAX_STUCK_RETRIES:
			_enter_yield_wait("max_retries_exhausted")
			return
		_was_stuck = true
		_reverse_timer = REVERSE_DURATION_SEC
		print("[DIAG][M2] stuck retry=%d/%d state=%s wp=%d/%d pos=%s goal=%s side=%.0f" % [
			_stuck_retries, MAX_STUCK_RETRIES, state, _wp_idx, _waypoints.size(), str(truck_node.position), str(goal), _avoid_side
		])
		if _stuck_retries >= DETOUR_RETRY_THRESHOLD:
			_handle_detour_recovery(is_arrive, goal, world_physics, player_pos, player_r)

	_move_truck_step(goal, dt, spd, world_physics, player_pos, player_r)

func _try_resume_from_yield(is_arrive: bool, goal: Vector3, world_physics: Node, player_pos: Vector3, player_r: float) -> void:
	if is_arrive and _wp_idx >= _waypoints.size() - 1:
		var sel := _select_clear_stop_pos(_primary_stop_pos, truck_yaw, world_physics, player_pos, player_r)
		if bool(sel["found"]):
			var cand_stop: Vector3 = sel["pos"]
			if _flat_dist(cand_stop, truck_node.position) < WP_REACH_DIST and _is_stop_accessible_for_boarding(truck_node.position, truck_yaw, world_physics, player_pos, player_r, false):
				_resume_from_yield(cand_stop, "stop_clear_here")
				return
			var d_alt := cand_stop - truck_node.position
			d_alt.y = 0.0
			if d_alt.length() > 0.25:
				var yaw_alt := atan2(-d_alt.x, -d_alt.z)
				var lk_alt := minf(d_alt.length(), LOOKAHEAD_DIST)
				if _has_forward_resume_path(yaw_alt, lk_alt, PROBE_RADIUS, world_physics, player_pos, player_r):
					_waypoints[_wp_idx] = cand_stop
					_resume_from_yield(cand_stop, "alt_stop_route_clear")
					return

	var d := goal - truck_node.position
	d.y = 0.0
	if d.length() > 0.1:
		var by := atan2(-d.x, -d.z)
		var lk := minf(d.length(), LOOKAHEAD_DIST)
		if _has_forward_resume_path(by, lk, PROBE_RADIUS, world_physics, player_pos, player_r):
			_resume_from_yield(goal, "route_clear")

func _has_forward_resume_path(base_yaw: float, look: float, radius: float, world_physics: Node, player_pos: Vector3, player_r: float) -> bool:
	if _is_path_clear(truck_node.position, base_yaw, look, radius, world_physics, player_pos, player_r):
		return true
	for deg in [18.0, 36.0, 56.0]:
		for s in [_avoid_side, -_avoid_side]:
			var cand := wrapf(base_yaw + deg_to_rad(deg * s), -PI, PI)
			if _is_path_clear(truck_node.position, cand, look, radius, world_physics, player_pos, player_r):
				return true
	return false

func _enter_yield_wait(reason: String) -> void:
	_yield_waiting = true
	_yield_recheck_timer = YIELD_RECHECK_SEC
	_reverse_timer = 0.0
	_stuck_timer = 0.0
	if not _yield_log_emitted:
		_yield_log_emitted = true
		print("[DIAG][M2] yield_wait state=%s reason=%s wp=%d/%d pos=%s" % [state, reason, _wp_idx, _waypoints.size(), str(truck_node.position)])

func _resume_from_yield(new_goal: Vector3, reason: String) -> void:
	_yield_waiting = false
	_yield_log_emitted = false
	_yield_recheck_timer = 0.0
	_was_stuck = false
	_stuck_retries = 0
	_stuck_timer = 0.0
	_no_path_scan_timer = 0.0
	_cached_steer_found = true
	_best_goal_dist = _flat_dist(truck_node.position, new_goal)
	print("[DIAG][M2] recovered state=%s reason=%s pos=%s wp=%d/%d" % [state, reason, str(truck_node.position), _wp_idx, _waypoints.size()])

func _handle_detour_recovery(is_arrive: bool, goal: Vector3, world_physics: Node, player_pos: Vector3, player_r: float) -> void:
	if is_arrive and _wp_idx < _waypoints.size() - 1:
		if truck_node.position.x >= goal.x - 8.0:
			_wp_idx += 1
			_detour_active = false
			_best_goal_dist = _flat_dist(truck_node.position, _waypoints[_wp_idx])
			return
		var detour_x := goal.x - 2.0
		for s in [_avoid_side, -_avoid_side]:
			var cand := Vector3(detour_x, 0.0, 5.0 * s)
			if _is_obb_clear(cand, -PI * 0.5, world_physics, player_pos, player_r, 0.15):
				if _detour_active:
					_waypoints[_wp_idx] = cand
				else:
					_waypoints.insert(_wp_idx, cand)
					_detour_active = true
				_best_goal_dist = _flat_dist(truck_node.position, cand)
				return
	elif is_arrive and _wp_idx == _waypoints.size() - 1:
		var sel := _select_clear_stop_pos(_primary_stop_pos, truck_yaw, world_physics, player_pos, player_r)
		if bool(sel["found"]):
			var alt: Vector3 = sel["pos"]
			if _flat_dist(alt, _waypoints[_wp_idx]) > 0.35:
				_waypoints[_wp_idx] = alt
				_best_goal_dist = _flat_dist(truck_node.position, alt)
	elif not is_arrive:
		var ahead_x := maxf(EXIT_POS.x, truck_node.position.x - 14.0)
		for s in [_avoid_side, -_avoid_side]:
			var cand := Vector3(ahead_x, 0.0, 5.5 * s)
			if _is_obb_clear(cand, PI * 0.5, world_physics, player_pos, player_r, 0.15):
				if _detour_active and _wp_idx < _waypoints.size() - 1:
					_waypoints[_wp_idx] = cand
				elif _wp_idx < _waypoints.size():
					_waypoints.insert(_wp_idx, cand)
					_detour_active = true
				_best_goal_dist = _flat_dist(truck_node.position, cand)
				return

func _move_truck_step(goal: Vector3, dt: float, spd: float, world_physics: Node, player_pos: Vector3, player_r: float) -> void:
	var d := goal - truck_node.position
	d.y = 0.0
	var dist := d.length()
	if dist < 0.05:
		return

	var old_pos := truck_node.position
	var move_step := 0.0
	var next_p := old_pos
	var desired_yaw := truck_yaw
	var apply_move := true

	if _reverse_timer > 0.0:
		_reverse_timer = maxf(0.0, _reverse_timer - dt)
		desired_yaw = wrapf(truck_yaw + _avoid_side * 1.9 * dt, -PI, PI)
		if _is_rear_swing_safe(old_pos, truck_yaw, desired_yaw, world_physics, player_pos, player_r):
			truck_yaw = desired_yaw
		var rev_fwd := Vector3(-sin(truck_yaw), 0.0, -cos(truck_yaw))
		move_step = -(spd * 0.45 * dt)
		next_p = old_pos + rev_fwd * move_step
	else:
		var base_yaw := atan2(-d.x, -d.z)
		var look := minf(dist, LOOKAHEAD_DIST)
		var probe_r := TURN_PROBE_RADIUS if absf(wrapf(base_yaw - truck_yaw, -PI, PI)) > 0.35 else PROBE_RADIUS
		var chosen_yaw := base_yaw

		if _is_path_clear(old_pos, base_yaw, look, probe_r, world_physics, player_pos, player_r):
			_cached_steer_found = true
			_no_path_scan_timer = 0.0
		else:
			_no_path_scan_timer -= dt
			if _no_path_scan_timer <= 0.0:
				var steer_res := _find_clear_yaw(base_yaw, look, probe_r, world_physics, player_pos, player_r)
				_cached_steer_yaw = float(steer_res["yaw"])
				_cached_steer_found = bool(steer_res["found"])
				_no_path_scan_timer = STEER_RESCAN_INTERVAL_SEC
			if _cached_steer_found:
				chosen_yaw = _cached_steer_yaw
			else:
				apply_move = false
				chosen_yaw = truck_yaw

		if apply_move:
			var diff := wrapf(chosen_yaw - truck_yaw, -PI, PI)
			desired_yaw = wrapf(truck_yaw + clampf(diff, -TURN_RATE * dt, TURN_RATE * dt), -PI, PI)
			if _is_rear_swing_safe(old_pos, truck_yaw, desired_yaw, world_physics, player_pos, player_r):
				truck_yaw = desired_yaw
			var turn_slow := 0.65 if absf(diff) > 0.75 else 1.0
			var fwd_step := Vector3(-sin(truck_yaw), 0.0, -cos(truck_yaw))
			move_step = minf(dist, spd * turn_slow * dt)
			next_p = old_pos + fwd_step * move_step

	if apply_move and world_physics != null and world_physics.has_method("resolve_obb"):
		var obb: Dictionary = world_physics.resolve_obb(next_p, truck_yaw, TRUCK_HALF_W, TRUCK_HALF_L, player_pos, player_r)
		next_p = obb["pos"]
	next_p.x = clampf(next_p.x, Cfg.MAP_MIN_X + TRUCK_HALF_W, Cfg.MAP_MAX_X - TRUCK_HALF_W)
	next_p.z = clampf(next_p.z, Cfg.MAP_MIN_Z + TRUCK_HALF_W, Cfg.MAP_MAX_Z - TRUCK_HALF_W)

	truck_node.position = next_p
	truck_node.rotation.y = truck_yaw

	var fwd := Vector3(-sin(truck_yaw), 0.0, -cos(truck_yaw))
	var delta_pos := next_p - old_pos
	delta_pos.y = 0.0
	var forward_disp := delta_pos.dot(fwd)
	if absf(forward_disp) > 0.001:
		var spin := -(forward_disp / WHEEL_RADIUS)
		for w in truck_refs.get("wheels", []):
			if w != null and is_instance_valid(w):
				(w as Node3D).rotation.x += spin

func _is_rear_swing_safe(pos: Vector3, old_yaw: float, new_yaw: float, world_physics: Node, player_pos: Vector3, player_r: float) -> bool:
	if world_physics == null or not world_physics.has_method("resolve_circle"):
		return true
	var tg_z := _get_tailgate_local_pos().z
	var old_rear := _pose_local_to_group(pos, old_yaw, Vector3(0.0, 0.0, tg_z - 0.55))
	var new_rear := _pose_local_to_group(pos, new_yaw, Vector3(0.0, 0.0, tg_z - 0.55))
	var old_res: Dictionary = world_physics.resolve_circle(old_rear, TRUCK_HALF_W, 0.0, false)
	var new_res: Dictionary = world_physics.resolve_circle(new_rear, TRUCK_HALF_W, 0.0, false)
	if bool(new_res.get("hit", false)) and not bool(old_res.get("hit", false)):
		return false
	if player_r > 0.0:
		var md := TRUCK_HALF_W + player_r
		var old_d2 := (old_rear.x - player_pos.x) * (old_rear.x - player_pos.x) + (old_rear.z - player_pos.z) * (old_rear.z - player_pos.z)
		var new_d2 := (new_rear.x - player_pos.x) * (new_rear.x - player_pos.x) + (new_rear.z - player_pos.z) * (new_rear.z - player_pos.z)
		if new_d2 < md * md and new_d2 < old_d2:
			return false
	return true

func _move_civilian_step(c: Dictionary, n: Node3D, target: Vector3, dt: float, t: float, side: float, open_tip_z: float, world_physics: Node, player_pos: Vector3, player_r: float) -> void:
	var d := target - n.position
	d.y = 0.0
	var dist := d.length()
	var is_3d := bool(c.get("is_3d", false))
	if dist < 0.001:
		if is_3d:
			_play_civ_clip(c.get("ap", null) as AnimationPlayer, CIV_IDLE_CLIPS)
		return
	var base_yaw := atan2(-d.x, -d.z)
	var step_len := minf(dist, CIV_SPEED * dt)
	var move_dir := d / dist
	if not _is_point_free_for_civ(n.position + move_dir * maxf(step_len, 0.55), world_physics, player_pos, player_r):
		var found := false
		for deg in [35.0, 65.0, 95.0]:
			for s in [side, -side]:
				var cand_yaw := wrapf(base_yaw + deg_to_rad(deg * s), -PI, PI)
				var cand_dir := Vector3(-sin(cand_yaw), 0.0, -cos(cand_yaw))
				var cand_pt := n.position + cand_dir * maxf(step_len, 0.65)
				if _is_point_free_for_civ(cand_pt, world_physics, player_pos, player_r) and not _is_inside_truck_hull_local(_group_to_truck_local(cand_pt), open_tip_z):
					move_dir = cand_dir
					found = true
					break
			if found:
				break
	var next_p := n.position + move_dir * step_len
	if world_physics != null and world_physics.has_method("resolve_circle"):
		var res: Dictionary = world_physics.resolve_circle(next_p, CIV_RADIUS, 0.0, false)
		next_p = res["pos"]
	if player_r > 0.0:
		var pdx := next_p.x - player_pos.x
		var pdz := next_p.z - player_pos.z
		var md := CIV_RADIUS + player_r
		var d2 := pdx * pdx + pdz * pdz
		if d2 < md * md:
			var pd := maxf(0.001, sqrt(d2))
			var ov := md - pd
			next_p.x += (pdx / pd) * ov
			next_p.z += (pdz / pd) * ov
	var pushed_local := _push_out_of_truck_hull_local(_group_to_truck_local(next_p), open_tip_z)
	next_p = _truck_local_to_group(pushed_local)
	n.position.x = next_p.x
	n.position.z = next_p.z
	if is_3d:
		n.position.y = 0.0
		_play_civ_clip(c.get("ap", null) as AnimationPlayer, CIV_WALK_CLIPS)
	else:
		n.position.y = absf(sin(t * 9.0 + float(c["phase"]))) * 0.06
	n.rotation.y = atan2(-move_dir.x, -move_dir.z)

func _is_inside_truck_hull_local(lp: Vector3, open_tip_z: float) -> bool:
	var hx := TRUCK_HALF_W + CIV_RADIUS
	var z_min := FRONT_LOCAL_Z - CIV_RADIUS
	var z_max := open_tip_z + CIV_REAR_TIP_MARGIN
	return absf(lp.x) < hx and lp.z > z_min and lp.z < z_max

func _push_out_of_truck_hull_local(lp: Vector3, open_tip_z: float) -> Vector3:
	if not _is_inside_truck_hull_local(lp, open_tip_z):
		return lp
	var hx := TRUCK_HALF_W + CIV_RADIUS
	var z_min := FRONT_LOCAL_Z - CIV_RADIUS
	var z_max := open_tip_z + CIV_REAR_TIP_MARGIN
	var ox := hx - absf(lp.x)
	var oz_front := lp.z - z_min
	var oz_rear := z_max - lp.z
	if ox <= oz_front and ox <= oz_rear:
		return Vector3(hx * (1.0 if lp.x >= 0.0 else -1.0), 0.0, lp.z)
	elif oz_front <= oz_rear:
		return Vector3(lp.x, 0.0, z_min)
	return Vector3(lp.x, 0.0, z_max)

func _complete_evacuation() -> void:
	if _evac_emitted:
		return
	_evac_emitted = true
	if truck_node != null and is_instance_valid(truck_node):
		truck_node.visible = false
	_set_state("done", "exit_reached")
	print("[DIAG][M2] evacuation_done boarded=%d/%d pos=%s" % [
		boarded_count,
		civilians.size(),
		str(truck_node.position) if (truck_node != null and is_instance_valid(truck_node)) else "null",
	])
	evacuated.emit()

func _find_clear_yaw(base_yaw: float, look: float, radius: float, world_physics: Node, player_pos: Vector3, player_r: float) -> Dictionary:
	for deg in [18.0, 36.0, 56.0, 78.0, 100.0]:
		for s in [_avoid_side, -_avoid_side]:
			var cand := wrapf(base_yaw + deg_to_rad(deg * s), -PI, PI)
			if _is_path_clear(truck_node.position, cand, look, radius, world_physics, player_pos, player_r):
				return {"yaw": cand, "found": true}
	for deg in [30.0, 60.0, 90.0, 120.0]:
		for s in [_avoid_side, -_avoid_side]:
			var cand := wrapf(base_yaw + deg_to_rad(deg * s), -PI, PI)
			if _is_path_clear(truck_node.position, cand, SHORT_LOOKAHEAD_DIST, radius - 0.08, world_physics, player_pos, player_r):
				return {"yaw": cand, "found": true}
	return {"yaw": base_yaw, "found": false}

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

func _is_obb_clear(pos: Vector3, yaw: float, world_physics: Node, player_pos: Vector3, player_r: float, margin: float = 0.0) -> bool:
	if pos.x < Cfg.MAP_MIN_X + TRUCK_HALF_W or pos.x > Cfg.MAP_MAX_X - TRUCK_HALF_W or pos.z < Cfg.MAP_MIN_Z + TRUCK_HALF_W or pos.z > Cfg.MAP_MAX_Z - TRUCK_HALF_W:
		return false
	if world_physics != null and world_physics.has_method("resolve_obb"):
		var obb: Dictionary = world_physics.resolve_obb(pos, yaw, TRUCK_HALF_W + margin, TRUCK_HALF_L + margin, player_pos, player_r)
		if bool(obb.get("hit", false)):
			return false
	elif player_r > 0.0:
		var dx := pos.x - player_pos.x
		var dz := pos.z - player_pos.z
		var md := TRUCK_HALF_W + margin + player_r
		if dx * dx + dz * dz < md * md:
			return false
	return true

func _is_stop_accessible_for_boarding(pos: Vector3, yaw: float, world_physics: Node, player_pos: Vector3, player_r: float, require_both_flanks: bool) -> bool:
	var obb_margin := 0.15 if require_both_flanks else 0.0
	if not _is_obb_clear(pos, yaw, world_physics, player_pos, player_r, obb_margin):
		return false
	var tg_local := _get_tailgate_local_pos()
	var open_tip_z := _get_tailgate_open_tip_local_z(tg_local.z)
	var rear_entry := _pose_local_to_group(pos, yaw, Vector3(tg_local.x, 0.0, open_tip_z + CIV_REAR_ENTRY_CLEARANCE))
	var rear_staging := _pose_local_to_group(pos, yaw, Vector3(tg_local.x, 0.0, open_tip_z + CIV_REAR_STAGE_CLEARANCE))
	if not _is_point_free_for_civ(rear_entry, world_physics, player_pos, player_r):
		return false
	if not _is_point_free_for_civ(rear_staging, world_physics, player_pos, player_r):
		return false
	var flank_r := _pose_local_to_group(pos, yaw, Vector3(CIV_FLANK_X, 0.0, open_tip_z + CIV_REAR_CLEAR_OFFSET))
	var flank_l := _pose_local_to_group(pos, yaw, Vector3(-CIV_FLANK_X, 0.0, open_tip_z + CIV_REAR_CLEAR_OFFSET))
	var r_ok := _is_point_free_for_civ(flank_r, world_physics, player_pos, player_r)
	var l_ok := _is_point_free_for_civ(flank_l, world_physics, player_pos, player_r)
	if require_both_flanks:
		if not (r_ok and l_ok):
			return false
	elif not (r_ok or l_ok):
		return false
	if _is_civ_segment_clear(evac_point, rear_staging, world_physics, player_pos, player_r):
		return true
	if r_ok and _is_civ_segment_clear(evac_point, flank_r, world_physics, player_pos, player_r):
		return true
	if l_ok and _is_civ_segment_clear(evac_point, flank_l, world_physics, player_pos, player_r):
		return true
	return false

func _is_civ_segment_clear(a: Vector3, b: Vector3, world_physics: Node, player_pos: Vector3, player_r: float) -> bool:
	var steps := 4
	for i in range(1, steps + 1):
		var p := a.lerp(b, float(i) / float(steps))
		if not _is_point_free_for_civ(p, world_physics, player_pos, player_r):
			return false
	return true

func _select_clear_stop_pos(primary: Vector3, yaw: float, world_physics: Node, player_pos: Vector3, player_r: float) -> Dictionary:
	var offsets := [
		Vector3(0.0, 0.0, 0.0),
		Vector3(0.0, 0.0, -1.5), Vector3(-2.0, 0.0, -1.2), Vector3(-3.5, 0.0, -0.8),
		Vector3(0.0, 0.0, -2.5), Vector3(-4.5, 0.0, 0.0), Vector3(3.0, 0.0, -1.5),
		Vector3(-6.0, 0.0, -0.5), Vector3(-2.5, 0.0, 1.8), Vector3(4.5, 0.0, -0.5),
		Vector3(-8.0, 0.0, -0.5), Vector3(-10.0, 0.0, 0.0), Vector3(6.0, 0.0, -1.0),
		Vector3(0.0, 0.0, 2.8), Vector3(-5.0, 0.0, 3.2), Vector3(-8.0, 0.0, -2.8),
	]
	for off in offsets:
		var cand: Vector3 = primary + off
		if _is_stop_accessible_for_boarding(cand, -PI * 0.5, world_physics, player_pos, player_r, true):
			return {"pos": cand, "found": true}
	for off in offsets:
		var cand: Vector3 = primary + off
		if _is_stop_accessible_for_boarding(cand, yaw, world_physics, player_pos, player_r, true):
			return {"pos": cand, "found": true}
	for off in offsets:
		var cand: Vector3 = primary + off
		if _is_stop_accessible_for_boarding(cand, -PI * 0.5, world_physics, player_pos, player_r, false):
			return {"pos": cand, "found": true}
	for off in offsets:
		var cand: Vector3 = primary + off
		if _is_stop_accessible_for_boarding(cand, yaw, world_physics, player_pos, player_r, false):
			return {"pos": cand, "found": true}
	return {"pos": primary, "found": false}

func _build_depart_waypoints() -> Array[Vector3]:
	var pts: Array[Vector3] = []
	if truck_node != null and is_instance_valid(truck_node) and absf(truck_node.position.z) >= 2.2:
		pts.append(Vector3(truck_node.position.x - 12.0, 0.0, 0.0))
	pts.append(EXIT_POS)
	return pts

func _choose_clear_side(local_x: float, tg_z: float, open_tip_z: float, world_physics: Node, player_pos: Vector3, player_r: float) -> float:
	var pref := 1.0 if local_x >= 0.0 else -1.0
	var rear_z := open_tip_z + CIV_REAR_CLEAR_OFFSET
	var flank_pref := _truck_local_to_group(Vector3(pref * CIV_FLANK_X, 0.0, rear_z))
	if _is_point_free_for_civ(flank_pref, world_physics, player_pos, player_r):
		return pref
	var flank_alt := _truck_local_to_group(Vector3(-pref * CIV_FLANK_X, 0.0, rear_z))
	if _is_point_free_for_civ(flank_alt, world_physics, player_pos, player_r):
		return -pref
	var mid_pref := _truck_local_to_group(Vector3(pref * CIV_FLANK_X, 0.0, tg_z))
	if _is_point_free_for_civ(mid_pref, world_physics, player_pos, player_r):
		return pref
	return -pref

func _is_point_free_for_civ(pos: Vector3, world_physics: Node, player_pos: Vector3, player_r: float) -> bool:
	if world_physics != null and world_physics.has_method("resolve_circle"):
		var res: Dictionary = world_physics.resolve_circle(pos, CIV_RADIUS, 0.0, false)
		if bool(res.get("hit", false)):
			return false
	if player_r > 0.0:
		var dx := pos.x - player_pos.x
		var dz := pos.z - player_pos.z
		var md := CIV_RADIUS + player_r
		if dx * dx + dz * dz < md * md:
			return false
	return true

func _get_tailgate_local_pos() -> Vector3:
	var tg := truck_refs.get("tailgate", null) as Node3D
	if tg != null and is_instance_valid(tg):
		return tg.position
	return TAILGATE_LOCAL_POS

func _get_tailgate_open_tip_local_z(hinge_z: float) -> float:
	var open_rad := deg_to_rad(TAILGATE_OPEN_DEG_X)
	return hinge_z + TAILGATE_HEIGHT * sin(open_rad) + (TAILGATE_THICKNESS * 0.5) * cos(open_rad)

func _pose_local_to_group(pos: Vector3, yaw: float, local_pt: Vector3) -> Vector3:
	return pos + (Basis(Vector3.UP, yaw) * local_pt)

func _truck_local_to_group(local_pt: Vector3) -> Vector3:
	if truck_node != null and is_instance_valid(truck_node):
		if truck_node.is_inside_tree() and is_inside_tree():
			return to_local(truck_node.to_global(local_pt))
		return truck_node.position + (Basis(Vector3.UP, truck_yaw) * local_pt)
	return local_pt

func _group_to_truck_local(group_pt: Vector3) -> Vector3:
	if truck_node != null and is_instance_valid(truck_node):
		if truck_node.is_inside_tree() and is_inside_tree():
			return truck_node.to_local(to_global(group_pt))
		return Basis(Vector3.UP, truck_yaw).inverse() * (group_pt - truck_node.position)
	return group_pt

func _set_tailgate_open(open: bool) -> void:
	var tg := truck_refs.get("tailgate", null) as Node3D
	if tg != null and is_instance_valid(tg):
		tg.rotation_degrees.x = TAILGATE_OPEN_DEG_X if open else 0.0

func _set_state(new_state: String, reason: String) -> void:
	if state == new_state:
		return
	var prev := state
	state = new_state
	var pos_str := str(truck_node.position) if (truck_node != null and is_instance_valid(truck_node)) else "null"
	print("[DIAG][M2] state %s->%s reason=%s pos=%s boarded=%d/%d" % [prev, new_state, reason, pos_str, boarded_count, civilians.size()])

func _reset_motion_guards(goal: Vector3) -> void:
	_best_goal_dist = _flat_dist(truck_node.position, goal) if (truck_node != null and is_instance_valid(truck_node)) else INF
	_stuck_timer = 0.0
	_stuck_retries = 0
	_reverse_timer = 0.0
	_yield_waiting = false
	_yield_recheck_timer = 0.0
	_yield_log_emitted = false
	_no_path_scan_timer = 0.0
	_cached_steer_found = true

static func _get_player_pos(player: Node) -> Vector3:
	if player is Node3D and is_instance_valid(player):
		return (player as Node3D).position
	return Vector3(9999.0, 0.0, 9999.0)

static func _get_player_radius(player: Node) -> float:
	if player is Node3D and is_instance_valid(player) and player.has_method("get_hull_radius"):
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
