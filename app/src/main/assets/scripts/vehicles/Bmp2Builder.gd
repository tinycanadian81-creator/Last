extends RefCounted
class_name Bmp2Builder

static func _transform_to_ancestor(node: Node3D, ancestor: Node3D) -> Transform3D:
	var xf: Transform3D = node.transform
	var cur: Node = node.get_parent()
	while cur != null and cur != ancestor:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf

static func _mesh_aabb_in_ancestor(mi: MeshInstance3D, ancestor: Node3D) -> AABB:
	var xf: Transform3D = _transform_to_ancestor(mi, ancestor)
	var ab: AABB = mi.mesh.get_aabb()
	var out := AABB(xf * ab.position, Vector3.ZERO)
	for sx in [0.0, 1.0]:
		for sy in [0.0, 1.0]:
			for sz in [0.0, 1.0]:
				var corner := ab.position + Vector3(ab.size.x * sx, ab.size.y * sy, ab.size.z * sz)
				out = out.expand(xf * corner)
	return out

static func build() -> Dictionary:
	var root := Node3D.new()
	root.name = "BMP2_Model"
	var body_pivot := Node3D.new()
	body_pivot.name = "BodyPivot"
	root.add_child(body_pivot)

	var track_mats: Array = []
	var turret_pivot := Node3D.new()
	turret_pivot.name = "BmpTurret"
	turret_pivot.position = Vector3(0.0, 1.55, -0.30)
	body_pivot.add_child(turret_pivot)

	var muzzle_local := Vector3(0.0, 0.15, -2.85)
	var gun_pivot_local := Vector3(0.0, 0.15, -0.40)
	var moved_ok: bool = false

	var scene: PackedScene = load("res://models/vehicles/bmp2_new.glb")
	if scene != null:
		var hull := scene.instantiate() as Node3D
		hull.scale = Vector3.ONE
		hull.rotation.y = PI * 0.5
		body_pivot.add_child(hull)

		var seen_mats: Dictionary = {}
		for n in hull.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			if mi.mesh == null:
				continue
			for si in mi.mesh.get_surface_count():
				var m: Material = mi.get_active_material(si)
				if m == null:
					m = mi.mesh.surface_get_material(si)
				if m is StandardMaterial3D:
					var sm := m as StandardMaterial3D
					var mname: String = sm.resource_name.to_lower()
					if ("bmp2-track_7" in mname or "bmp2-wheels_4" in mname or "bmp2-wheels_5" in mname or "track" in mname or "wheel" in mname):
						var dup: StandardMaterial3D
						if seen_mats.has(sm):
							dup = seen_mats[sm] as StandardMaterial3D
						else:
							dup = sm.duplicate() as StandardMaterial3D
							dup.texture_repeat = true
							seen_mats[sm] = dup
							track_mats.append(dup)
						mi.set_surface_override_material(si, dup)

		# Move ONLY the single real turret group node [5] turret.002 as ONE welded piece.
		# Its children already include gun, ATGM, turret hatches, sights, and ALL smoke launchers.
		# Hull doors (port.*), hull hatches (hatch3..8), and driver periscopes (lens.004/lens.005)
		# remain attached to [3] hull.002.
		var turret_node: Node3D = hull.find_child("turret.002", true, false) as Node3D
		if turret_node != null:
			var turret_mesh: MeshInstance3D = null
			for n in turret_node.find_children("*", "MeshInstance3D", true, false):
				var mi := n as MeshInstance3D
				if "turret.002_bmp2-turret" in String(mi.name).to_lower():
					turret_mesh = mi
					break
			if turret_mesh != null and turret_mesh.mesh != null:
				var tab: AABB = _mesh_aabb_in_ancestor(turret_mesh, body_pivot)
				var ctr: Vector3 = tab.get_center()
				turret_pivot.position = Vector3(ctr.x, tab.position.y, ctr.z)
			else:
				var txf: Transform3D = _transform_to_ancestor(turret_node, body_pivot)
				turret_pivot.position = Vector3(txf.origin.x, maxf(1.20, txf.origin.y), txf.origin.z)

			var pivot_inv: Transform3D = turret_pivot.transform.affine_inverse()
			var bp_xf: Transform3D = _transform_to_ancestor(turret_node, body_pivot)
			var old_p: Node = turret_node.get_parent()
			if old_p != null:
				old_p.remove_child(turret_node)
			turret_node.owner = null
			turret_pivot.add_child(turret_node)
			turret_node.transform = pivot_inv * bp_xf
			moved_ok = true

			var best_muzzle_z: float = -1.2
			var found_tip: bool = false
			var w_tip := Vector3.ZERO
			for n in turret_node.find_children("*", "MeshInstance3D", true, false):
				var mi := n as MeshInstance3D
				var low: String = String(mi.name).to_lower()
				if ("weapon.002" in low or "weapon2.002" in low) and mi.mesh != null:
					var wab: AABB = _mesh_aabb_in_ancestor(mi, turret_pivot)
					var tip_z: float = wab.position.z
					if tip_z < best_muzzle_z:
						best_muzzle_z = tip_z
						var wc: Vector3 = wab.get_center()
						w_tip = Vector3(wc.x, wc.y, tip_z - 0.12)
						found_tip = true
			if found_tip:
				gun_pivot_local = Vector3(w_tip.x, w_tip.y, -0.35)
				muzzle_local = Vector3(0.0, 0.0, w_tip.z - gun_pivot_local.z)

	var gun_pivot := Node3D.new()
	gun_pivot.name = "GunPivot"
	gun_pivot.position = gun_pivot_local
	turret_pivot.add_child(gun_pivot)

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.25, 0.27, 0.22)
	mat.metallic = 0.5
	var barrel := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.035
	cyl.bottom_radius = 0.05
	cyl.height = 2.4
	barrel.mesh = cyl
	barrel.material_override = mat
	barrel.rotation_degrees.x = 90.0
	barrel.position = Vector3(0.0, 0.0, -1.2)
	barrel.visible = false
	gun_pivot.add_child(barrel)

	var muzzle := Node3D.new()
	muzzle.name = "Muzzle"
	muzzle.position = muzzle_local
	gun_pivot.add_child(muzzle)

	var wheels: Array = []
	var steer: Array = []
	for i in 6:
		for side in [-1.0, 1.0]:
			var w := Node3D.new()
			w.position = Vector3(side * 1.25, 0.38, -2.2 + i * 0.88)
			root.add_child(w)
			var mi := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.34
			cm.bottom_radius = 0.34
			cm.height = 0.18
			cm.radial_segments = 12
			mi.mesh = cm
			mi.material_override = mat
			mi.rotation_degrees.z = 90.0
			mi.visible = false
			w.add_child(mi)
			wheels.append(w)

	var exhaust := Node3D.new()
	exhaust.name = "Exhaust"
	exhaust.position = Vector3(-0.85, 1.15, 2.35)
	body_pivot.add_child(exhaust)

	print("[BMP2] welded_turret=", moved_ok, " turret_pivot=", turret_pivot.position, " tracks=", track_mats.size(), " muzzle=", muzzle_local)

	return {
		"root": root,
		"body_pivot": body_pivot,
		"turret": turret_pivot,
		"gun_pivot": gun_pivot,
		"muzzle": muzzle,
		"mg_muzzle": muzzle,
		"wheels": wheels,
		"steer_pivots": steer,
		"exhaust": exhaust,
		"exhausts": [exhaust],
		"track_mats": track_mats,
	}
