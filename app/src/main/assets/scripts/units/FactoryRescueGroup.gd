extends Node3D
class_name FactoryRescueGroup

signal factory_rescued()

var state: String = "waiting" # waiting | convoy_arriving | boarding | departing | done
var kamaz_refs: Dictionary = {}
var kamaz_node: Node3D
var kamaz_yaw: float = 0.0
var vips: Array[Dictionary] = []
var pickup_pos: Vector3 = Vector3(58.0, 0.0, -40.0)
var _timer: float = 0.0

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
		vips.append({"node": n, "boarded": false})

	kamaz_refs = KamazBuilder.build()
	kamaz_node = kamaz_refs["root"]
	kamaz_node.position = Vector3(-135.0, 0.0, 0.0)
	kamaz_yaw = -PI * 0.5
	kamaz_node.rotation.y = kamaz_yaw
	kamaz_node.visible = false
	add_child(kamaz_node)
	state = "waiting"

func clear_group() -> void:
	for ch in get_children():
		ch.queue_free()
	vips.clear()
	kamaz_node = null

func call_kamaz_convoy() -> void:
	if state != "waiting":
		return
	kamaz_node.position = Vector3(-135.0, 0.0, 0.0)
	kamaz_node.visible = true
	state = "convoy_arriving"
	_timer = 0.0

func tick(dt: float, t: float, player: Node, world_physics: Node) -> void:
	if state == "waiting":
		for i in vips.size():
			(vips[i]["node"] as Node3D).position.y = absf(sin(t * 2.2 + float(i))) * 0.04
		return

	if state == "convoy_arriving":
		var wp := Vector3(pickup_pos.x, 0.0, pickup_pos.z + 5.0) if kamaz_node.position.x > pickup_pos.x - 18.0 else Vector3(pickup_pos.x - 20.0, 0.0, 0.0)
		if _move_kamaz(wp, dt, 13.0, player, world_physics):
			if kamaz_node.position.distance_to(Vector3(pickup_pos.x, 0.0, pickup_pos.z + 5.0)) < 4.0:
				state = "boarding"
				_timer = 0.0
	elif state == "boarding":
		_timer += dt
		var all_in := true
		for v in vips:
			if bool(v["boarded"]):
				continue
			all_in = false
			var n: Node3D = v["node"]
			var d := kamaz_node.position - n.position
			d.y = 0.0
			var dist := d.length()
			if dist < 2.2:
				v["boarded"] = true
				n.visible = false
			else:
				n.position += (d / dist) * minf(dist, 4.0 * dt)
		if all_in or _timer > 6.5:
			state = "departing"
	elif state == "departing":
		var wp := Vector3(-135.0, 0.0, 0.0) if absf(kamaz_node.position.z) < 4.0 else Vector3(kamaz_node.position.x - 12.0, 0.0, 0.0)
		if _move_kamaz(wp, dt, 14.0, player, world_physics):
			if kamaz_node.position.x <= -125.0:
				kamaz_node.visible = false
				state = "done"
				factory_rescued.emit()

func _move_kamaz(goal: Vector3, dt: float, spd: float, player: Node, world_physics: Node) -> bool:
	var d := goal - kamaz_node.position
	d.y = 0.0
	var dist := d.length()
	if dist < 2.4:
		return true
	var want_yaw := atan2(-d.x, -d.z)
	var diff := wrapf(want_yaw - kamaz_yaw, -PI, PI)
	kamaz_yaw = wrapf(kamaz_yaw + clampf(diff, -2.2 * dt, 2.2 * dt), -PI, PI)
	var fwd := Vector3(-sin(kamaz_yaw), 0.0, -cos(kamaz_yaw))
	var next_p := kamaz_node.position + fwd * minf(dist, spd * dt)
	if world_physics != null and world_physics.has_method("resolve_obb"):
		var pp: Vector3 = player.position if player != null else Vector3(9999, 0, 9999)
		var pr := float(player.get_hull_radius()) if (player != null and player.has_method("get_hull_radius")) else 0.0
		var obb: Dictionary = world_physics.resolve_obb(next_p, kamaz_yaw, 1.35, 3.35, pp, pr)
		next_p = obb["pos"]
	kamaz_node.position = next_p
	kamaz_node.rotation.y = kamaz_yaw
	for w in kamaz_refs.get("wheels", []):
		(w as Node3D).rotation.x -= (spd * dt) / 0.58
	return false

static func _box(sz: Vector3, mat: Material) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = sz
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = mat
	return mi
