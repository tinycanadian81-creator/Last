extends Node3D
class_name CivilianRescueGroup

signal evacuated()

var state: String = "waiting" # waiting | truck_arriving | boarding | departing | done
var truck_refs: Dictionary = {}
var truck_node: Node3D
var truck_yaw: float = 0.0
var civilians: Array[Dictionary] = []
var evac_point: Vector3 = Vector3(-272.0, 0.0, -12.5)
var _timer: float = 0.0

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
		var off := Vector3(-4.0 + float(i % 3) * 2.4, 0.0, -1.5 + float(i / 3) * 2.2)
		n.position = evac_point + off
		add_child(n)
		var mc := StandardMaterial3D.new(); mc.albedo_color = coats[i % coats.size()]
		for lx in [-0.10, 0.10]:
			var leg := _box(Vector3(0.13, 0.68, 0.14), m_pants)
			leg.position = Vector3(lx, 0.34, 0.0)
			n.add_child(leg)
		var torso := _box(Vector3(0.40, 0.56, 0.24), mc)
		torso.position = Vector3(0.0, 0.96, 0.0)
		n.add_child(torso)
		var head := _box(Vector3(0.21, 0.22, 0.21), m_skin)
		head.position = Vector3(0.0, 1.36, 0.0)
		n.add_child(head)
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

func call_ural_evac() -> void:
	if state != "waiting":
		return
	if truck_node == null or not is_instance_valid(truck_node):
		push_error("[DIAG][M2] CivilianRescueGroup.call_ural_evac: truck_node invalid (state=%s)" % state)
		return
	truck_node.position = Vector3(-395.0, 0.0, 0.0)
	truck_node.visible = true
	state = "truck_arriving"
	_timer = 0.0
	print("[DIAG][M2] CivilianRescueGroup.call_ural_evac started pos=%s" % str(truck_node.position))

func tick(dt: float, t: float, player: Node, world_physics: Node) -> void:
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
				n.visible = false
			else:
				n.position += (d / dist) * minf(dist, 4.2 * dt)
				n.position.y = absf(sin(t * 9.0 + float(c["phase"]))) * 0.06
				n.rotation.y = atan2(-d.x, -d.z)
		if all_in or _timer > 7.5:
			var tg: Node3D = truck_refs.get("tailgate", null)
			if tg != null:
				tg.rotation_degrees.x = 0.0
			state = "departing"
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
