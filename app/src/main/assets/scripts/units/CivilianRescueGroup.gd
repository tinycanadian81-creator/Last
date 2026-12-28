extends Node3D
class_name CivilianRescueGroup

signal evacuated()

# Stuck/timeout guards mirror FactoryRescueGroup: the Ural must never
# soft-lock village_evac by wedging on a wreck or the player forever.
const STUCK_PROGRESS_DIST := 0.75
const STUCK_TIMEOUT_SEC := 2.5
const REVERSE_DURATION_SEC := 0.85
const MAX_STUCK_RETRIES := 4
const MAX_TRANSIT_SEC := 75.0

var state: String = "waiting" # waiting | truck_arriving | boarding | departing | done | failed
var boarded_count: int = 0
var truck_refs: Dictionary = {}
var truck_node: Node3D
var truck_yaw: float = 0.0
var civilians: Array[Dictionary] = []
var evac_point: Vector3 = Vector3(-272.0, 0.0, -12.5)
var _timer: float = 0.0
var _transit_timer: float = 0.0
var _stuck_anchor: Vector3 = Vector3.ZERO
var _stuck_timer: float = 0.0
var _stuck_retries: int = 0
var _reverse_timer: float = 0.0
var _avoid_side: float = 1.0

func setup(p_evac_point: Vector3) -> void:
	clear_group()
	evac_point = p_evac_point
	var coats := [
		Color(0.22, 0.36, 0.56), Color(0.62, 0.24, 0.22), Color(0.28, 0.42, 0.28),
		Color(0.45, 0.36, 0.24), Color(0.32, 0.32, 0.38), Color(0.55, 0.44, 0.20),
	]
	var m_skin := StandardMaterial3D.new(); m_skin.albedo_color = Color(0.86, 0.70, 0.58)
	var m_pants := StandardMaterial3D.new(); m_pants.albedo_color = Color(0.18, 0.20, 0.24)

	for i in 6:
		var n := Node3D.new()
		var off := Vector3(-4.0 + float(i % 3) * 2.4, 0.0, -1.5 + float(floori(float(i) / 3.0)) * 2.2)
		n.position = evac_point + off
		add_child(n)
		var paths := ["res://models/civilians/man_casual.gltf", "res://models/civilians/woman_casual.gltf", "res://models/civilians/man_hoodie.gltf", "res://models/civilians/woman_worker.gltf"]
		var scene: PackedScene = load(paths[i % paths.size()])
		if scene != null:
			var inst := scene.instantiate() as Node3D
			n.add_child(inst)
			var ap := inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
			if ap == null:
				ap = AnimationPlayer.new(); inst.add_child(ap)
			var lib_scene: PackedScene = load("res://models/animations/ual1_standard.glb")
			if lib_scene != null:
				var lib_inst := lib_scene.instantiate()
				var lib_ap := lib_inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
				if lib_ap != null:
					for lib_name in lib_ap.get_animation_library_list():
						if not ap.has_animation_library(lib_name):
							ap.add_animation_library(lib_name, lib_ap.get_animation_library(lib_name))
				lib_inst.queue_free()
			for clip in ["Idle", "Wave", "idle"]:
				if ap.has_animation(clip):
					ap.play(clip); break
		civilians.append({"node": n, "boarded": false, "phase": float(i) * 0.9})

	truck_refs = Ural4320Builder.build()
	truck_node = truck_refs["root"]
	truck_node.position = Vector3(-435.0, 0.0, 0.0)
	truck_yaw = -PI * 0.5
	truck_node.rotation.y = truck_yaw
	truck_node.visible = false
	add_child(truck_node)
	state = "waiting"

func clear_group() -> void:
	for ch in get_children():
		ch.queue_free()
	civilians.clear()
	truck_node = null
	boarded_count = 0
	_timer = 0.0
	_transit_timer = 0.0
	_stuck_timer = 0.0
	_stuck_retries = 0
	_reverse_timer = 0.0

func get_boarded_count() -> int:
	return boarded_count

func get_total_civilians() -> int:
	return civilians.size()

func call_ural_evac() -> void:
	if state != "waiting":
		return
	if truck_node == null or not is_instance_valid(truck_node):
		push_error("[DIAG][M2] CivilianRescueGroup.call_ural_evac: truck_node invalid (state=%s)" % state)
		state = "failed"
		return
	truck_node.position = Vector3(-395.0, 0.0, 0.0)
	truck_node.visible = true
	state = "truck_arriving"
	_timer = 0.0
	_transit_timer = 0.0
	_stuck_anchor = truck_node.position
	_stuck_timer = 0.0
	_stuck_retries = 0
	_reverse_timer = 0.0
	print("[DIAG][M2] CivilianRescueGroup.call_ural_evac started pos=%s" % str(truck_node.position))

func tick(dt: float, t: float, player: Node, world_physics: Node) -> void:
	if state == "done" or state == "failed":
		return
	if state == "truck_arriving" or state == "departing":
		if truck_node == null or not is_instance_valid(truck_node):
			push_error("[DIAG][M2] CivilianRescueGroup.tick: truck_node lost in state=%s" % state)
			state = "failed"
			return
		_transit_timer += dt
		if _transit_timer > MAX_TRANSIT_SEC:
			push_error("[DIAG][M2] Ural transit timeout state=%s pos=%s" % [state, str(truck_node.position)])
			# If people are already aboard and the truck is most of the way
			# out, count the evacuation; otherwise fail the mission cleanly
			# instead of waiting forever.
			if state == "departing" and boarded_count > 0:
				truck_node.visible = false
				state = "done"
				evacuated.emit()
			else:
				state = "failed"
			return
	if state == "waiting":
		for c in civilians:
			var n: Node3D = c["node"]
			n.position.y = absf(sin(t * 2.5 + float(c["phase"]))) * 0.04
		return

	if state == "truck_arriving":
		var wp := Vector3(evac_point.x, 0.0, -5.5) if absf(truck_node.position.x - evac_point.x) < 16.0 else Vector3(evac_point.x - 14.0, 0.0, 0.0)
		if _move_truck_toward(wp, dt, 13.5, player, world_physics):
			if truck_node.position.distance_to(Vector3(evac_point.x, 0.0, -5.5)) < 3.5:
				state = "boarding"
				_timer = 0.0
				var tg: Node3D = truck_refs.get("tailgate", null)
				if tg != null:
					tg.rotation_degrees.x = -85.0
	elif state == "boarding":
		_timer += dt
		var bed_pos := truck_node.position + Vector3(0.0, 0.2, 2.5)
		var all_in := true
		for c in civilians:
			if bool(c["boarded"]):
				continue
			all_in = false
			var n: Node3D = c["node"]
			var d := bed_pos - n.position
			d.y = 0.0
			var dist := d.length()
			if dist < 1.8:
				c["boarded"] = true
				boarded_count += 1
				n.visible = false
			else:
				n.position += (d / dist) * minf(dist, 4.2 * dt)
				n.position.y = absf(sin(t * 9.0 + float(c["phase"]))) * 0.06
				n.rotation.y = atan2(-d.x, -d.z)
		if all_in or _timer > 7.5:
			if boarded_count <= 0:
				push_error("[DIAG][M2] Boarding finished with 0/%d civilians aboard" % civilians.size())
				state = "failed"
				return
			var tg: Node3D = truck_refs.get("tailgate", null)
			if tg != null:
				tg.rotation_degrees.x = 0.0
			state = "departing"
			_transit_timer = 0.0
			_stuck_anchor = truck_node.position
			_stuck_timer = 0.0
			_stuck_retries = 0
			_reverse_timer = 0.0
	elif state == "departing":
		var wp := Vector3(-435.0, 0.0, 0.0) if absf(truck_node.position.z) < 2.2 else Vector3(truck_node.position.x - 12.0, 0.0, 0.0)
		if _move_truck_toward(wp, dt, 14.5, player, world_physics):
			if truck_node.position.x <= -420.0:
				truck_node.visible = false
				state = "done"
				evacuated.emit()

func _move_truck_toward(goal: Vector3, dt: float, spd: float, player: Node, world_physics: Node) -> bool:
	var d := goal - truck_node.position
	d.y = 0.0
	var dist := d.length()
	if dist < 2.2:
		return true
	# Anti-stuck: bounded reverse-and-steer recovery, then fail cleanly.
	if truck_node.position.distance_to(_stuck_anchor) > STUCK_PROGRESS_DIST:
		_stuck_anchor = truck_node.position
		_stuck_timer = 0.0
		_stuck_retries = 0
	else:
		_stuck_timer += dt
	if _stuck_timer >= STUCK_TIMEOUT_SEC and _reverse_timer <= 0.0:
		_stuck_retries += 1
		_avoid_side = -_avoid_side
		_stuck_timer = 0.0
		_stuck_anchor = truck_node.position
		push_warning("[DIAG][M2] Ural stuck retry=%d/%d state=%s pos=%s" % [_stuck_retries, MAX_STUCK_RETRIES, state, str(truck_node.position)])
		if _stuck_retries > MAX_STUCK_RETRIES:
			if state == "departing" and boarded_count > 0:
				truck_node.visible = false
				state = "done"
				evacuated.emit()
			else:
				state = "failed"
			return true
		_reverse_timer = REVERSE_DURATION_SEC
	if _reverse_timer > 0.0:
		_reverse_timer = maxf(0.0, _reverse_timer - dt)
		truck_yaw = wrapf(truck_yaw + _avoid_side * 1.9 * dt, -PI, PI)
		var rev_fwd := Vector3(-sin(truck_yaw), 0.0, -cos(truck_yaw))
		var rev_p := truck_node.position + rev_fwd * (-(spd * 0.45 * dt))
		if world_physics != null and world_physics.has_method("resolve_obb"):
			var pp2: Vector3 = player.position if player != null else Vector3(9999, 0, 9999)
			var pr2 := float(player.get_hull_radius()) if (player != null and player.has_method("get_hull_radius")) else 0.0
			rev_p = (world_physics.resolve_obb(rev_p, truck_yaw, 1.35, 3.4, pp2, pr2) as Dictionary)["pos"]
		truck_node.position = rev_p
		truck_node.rotation.y = truck_yaw
		return false
	var want_yaw := atan2(-d.x, -d.z)
	var diff := wrapf(want_yaw - truck_yaw, -PI, PI)
	truck_yaw = wrapf(truck_yaw + clampf(diff, -2.2 * dt, 2.2 * dt), -PI, PI)
	var fwd := Vector3(-sin(truck_yaw), 0.0, -cos(truck_yaw))
	var next_p := truck_node.position + fwd * minf(dist, spd * dt)
	if world_physics != null and world_physics.has_method("resolve_obb"):
		var pp: Vector3 = player.position if player != null else Vector3(9999, 0, 9999)
		var pr := float(player.get_hull_radius()) if (player != null and player.has_method("get_hull_radius")) else 0.0
		var obb: Dictionary = world_physics.resolve_obb(next_p, truck_yaw, 1.35, 3.4, pp, pr)
		next_p = obb["pos"]
	truck_node.position = next_p
	truck_node.rotation.y = truck_yaw
	for w in truck_refs.get("wheels", []):
		(w as Node3D).rotation.x -= (spd * dt) / 0.60
	return false

static func _box(sz: Vector3, mat: Material) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = sz
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = mat
	return mi
