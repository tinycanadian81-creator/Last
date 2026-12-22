extends RefCounted
class_name Btr80Builder

const GLB_PATH := "res://models/vehicles/btr80a/btr80a.glb"

static func build() -> Dictionary:
	var scene: PackedScene = ResourceLoader.load(GLB_PATH)
	if scene == null:
		push_error("Btr80Builder: Failed to load %s" % GLB_PATH)
		return _build_fallback()

	var root := scene.instantiate() as Node3D
	if root == null:
		push_error("Btr80Builder: Instantiated root is not Node3D")
		return _build_fallback()
	root.name = "BTR80A_Model"

	var body_pivot: Node3D = root.get_node_or_null("BodyPivot")
	if body_pivot == null:
		push_error("Btr80Builder: BodyPivot missing in imported GLB")
		root.queue_free()
		return _build_fallback()

	var turret: Node3D = body_pivot.get_node_or_null("TurretPivot")
	if turret == null:
		turret = Node3D.new()
		turret.name = "TurretPivot"
		turret.position = Vector3(0.0, 1.8432, -0.8656)
		body_pivot.add_child(turret)

	var gun_pivot := Node3D.new()
	gun_pivot.name = "GunPivot"
	gun_pivot.position = Vector3(0.0, 0.34, -0.45)
	turret.add_child(gun_pivot)

	var barrel_recoil := Node3D.new()
	barrel_recoil.name = "BarrelRecoil"
	gun_pivot.add_child(barrel_recoil)

	var muzzle_30 := Node3D.new()
	muzzle_30.name = "Muzzle30mm"
	muzzle_30.position = Vector3(0.018, 0.042, -1.56)
	barrel_recoil.add_child(muzzle_30)

	var muzzle_pkt := Node3D.new()
	muzzle_pkt.name = "MuzzlePKT"
	muzzle_pkt.position = Vector3(0.18, 0.0, -0.52)
	barrel_recoil.add_child(muzzle_pkt)

	var exhaust_nodes: Array[Node3D] = []
	for side in [-1.0, 1.0]:
		var ex_pt := Node3D.new()
		ex_pt.name = "Exhaust_" + ("L" if side < 0.0 else "R")
		ex_pt.position = Vector3(side * 1.12, 1.30, 2.72)
		body_pivot.add_child(ex_pt)
		exhaust_nodes.append(ex_pt)

	var wheels: Array[Node3D] = []
	var steer_pivots: Array[Node3D] = []
	for ai in 4:
		for si in 2:
			if ai < 2:
				var steer: Node3D = root.get_node_or_null("SteerPivot_%d_%d" % [ai, si])
				if steer != null:
					steer_pivots.append(steer)
					var spin: Node3D = steer.get_node_or_null("WheelPivot_%d_%d" % [ai, si])
					if spin != null:
						wheels.append(spin)
			else:
				var spin: Node3D = root.get_node_or_null("WheelPivot_%d_%d" % [ai, si])
				if spin != null:
					wheels.append(spin)

	var seats: Array[Node3D] = []
	for sp in [
		Vector3(-0.76, 1.78, 0.42),
		Vector3(0.76, 1.78, 0.42),
		Vector3(-0.76, 1.78, 1.48),
		Vector3(0.76, 1.78, 1.48),
	]:
		var s_node := Node3D.new()
		s_node.position = sp
		body_pivot.add_child(s_node)
		seats.append(s_node)

	return {
		"root": root,
		"body_pivot": body_pivot,
		"turret": turret,
		"gun_pivot": gun_pivot,
		"barrel_recoil": barrel_recoil,
		"muzzle": muzzle_30,
		"mg_muzzle": muzzle_pkt,
		"wheels": wheels,
		"steer_pivots": steer_pivots,
		"exhausts": exhaust_nodes,
		"seats": seats,
	}

static func _build_fallback() -> Dictionary:
	var root := Node3D.new()
	var body_pivot := Node3D.new()
	root.add_child(body_pivot)
	var turret := Node3D.new()
	body_pivot.add_child(turret)
	var gp := Node3D.new()
	turret.add_child(gp)
	var br := Node3D.new()
	gp.add_child(br)
	var m := Node3D.new()
	br.add_child(m)
	var mg := Node3D.new()
	br.add_child(mg)
	return {
		"root": root,
		"body_pivot": body_pivot,
		"turret": turret,
		"gun_pivot": gp,
		"barrel_recoil": br,
		"muzzle": m,
		"mg_muzzle": mg,
		"wheels": [],
		"steer_pivots": [],
		"exhausts": [],
		"seats": [],
	}
