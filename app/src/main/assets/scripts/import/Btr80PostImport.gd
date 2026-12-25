@tool
extends EditorScenePostImport

const SCALE_M := 0.001
const RAW_OFFSET := Vector3(-1.2858, 0.0532, -2.0356)
const TURRET_PIVOT := Vector3(0.0, 1.8432, -0.8656)

const AXLE_Y_RAW := [135.6, 1451.4, 2997.4, 4268.7]
const SIDE_X_RAW := [-2438.2, -133.3] # 0 = +X right in Godot, 1 = -X left in Godot

func _post_import(scene: Node) -> Object:
	var root := Node3D.new()
	root.name = "BTR80A_Imported"

	var body_pivot := Node3D.new()
	body_pivot.name = "BodyPivot"
	root.add_child(body_pivot)
	body_pivot.owner = root

	var turret_pivot := Node3D.new()
	turret_pivot.name = "TurretPivot"
	turret_pivot.position = TURRET_PIVOT
	body_pivot.add_child(turret_pivot)
	turret_pivot.owner = root

	var wheel_pivots: Array[Node3D] = []
	var wheel_centers_godot: Array[Vector3] = []
	for ai in 4:
		var ay_raw := float(AXLE_Y_RAW[ai])
		for si in 2:
			var sx_raw := float(SIDE_X_RAW[si])
			var w_pos := _raw_to_godot(Vector3(sx_raw, ay_raw, 460.2))
			wheel_centers_godot.append(w_pos)
			var parent_node: Node3D = root
			if ai < 2:
				var steer := Node3D.new()
				steer.name = "SteerPivot_%d_%d" % [ai, si]
				steer.position = w_pos
				root.add_child(steer)
				steer.owner = root
				parent_node = steer
			var spin := Node3D.new()
			spin.name = "WheelPivot_%d_%d" % [ai, si]
			spin.position = Vector3.ZERO if ai < 2 else w_pos
			parent_node.add_child(spin)
			spin.owner = root
			wheel_pivots.append(spin)

	# Collect buckets: part_key -> mat_name -> {mat, verts, norms, uvs}
	var buckets: Dictionary = {}
	var mesh_nodes: Array[MeshInstance3D] = []
	_gather_meshes(scene, mesh_nodes)

	for mi in mesh_nodes:
		var mesh := mi.mesh
		if mesh == null:
			continue
		for surf_idx in mesh.get_surface_count():
			var mat := mesh.surface_get_material(surf_idx)
			var mat_name := mat.resource_name if (mat != null and mat.resource_name != "") else ("mat_%d" % surf_idx)
			var tuned_mat := _tune_material(mat, mat_name)
			var arrays := mesh.surface_get_arrays(surf_idx)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]

			var has_norms := norms.size() == verts.size()
			var has_uvs := uvs.size() == verts.size()
			var tri_count := indices.size() / 3 if indices.size() > 0 else verts.size() / 3

			for t in tri_count:
				var i0 := indices[t * 3] if indices.size() > 0 else (t * 3)
				var i1 := indices[t * 3 + 1] if indices.size() > 0 else (t * 3 + 1)
				var i2 := indices[t * 3 + 2] if indices.size() > 0 else (t * 3 + 2)

				var rv0 := verts[i0]
				var rv1 := verts[i1]
				var rv2 := verts[i2]
				var rc := (rv0 + rv1 + rv2) / 3.0

				var part_key := _classify_triangle(rc)
				var origin := Vector3.ZERO
				if part_key == "turret":
					origin = TURRET_PIVOT
				elif part_key.begins_with("wheel_"):
					var wi := int(part_key.substr(6))
					origin = wheel_centers_godot[wi]

				if not buckets.has(part_key):
					buckets[part_key] = {}
				var p_dict: Dictionary = buckets[part_key]
				if not p_dict.has(mat_name):
					p_dict[mat_name] = {
						"mat": tuned_mat,
						"verts": PackedVector3Array(),
						"norms": PackedVector3Array(),
						"uvs": PackedVector2Array(),
					}
				var b: Dictionary = p_dict[mat_name]
				var bv: PackedVector3Array = b["verts"]
				var bn: PackedVector3Array = b["norms"]
				var bu: PackedVector2Array = b["uvs"]

				bv.append(_raw_to_godot(rv0) - origin)
				bv.append(_raw_to_godot(rv1) - origin)
				bv.append(_raw_to_godot(rv2) - origin)
				if has_norms:
					bn.append(_raw_dir_to_godot(norms[i0]))
					bn.append(_raw_dir_to_godot(norms[i1]))
					bn.append(_raw_dir_to_godot(norms[i2]))
				if has_uvs:
					bu.append(uvs[i0])
					bu.append(uvs[i1])
					bu.append(uvs[i2])
				b["verts"] = bv
				b["norms"] = bn
				b["uvs"] = bu

	for part_key in buckets.keys():
		var arr_mesh := ArrayMesh.new()
		var p_dict: Dictionary = buckets[part_key]
		for mat_name in p_dict.keys():
			var b: Dictionary = p_dict[mat_name]
			var bv: PackedVector3Array = b["verts"]
			if bv.is_empty():
				continue
			var st_arr := []
			st_arr.resize(Mesh.ARRAY_MAX)
			st_arr[Mesh.ARRAY_VERTEX] = bv
			var bn: PackedVector3Array = b["norms"]
			if bn.size() == bv.size():
				st_arr[Mesh.ARRAY_NORMAL] = bn
			var bu: PackedVector2Array = b["uvs"]
			if bu.size() == bv.size():
				st_arr[Mesh.ARRAY_TEX_UV] = bu
			var surf_idx := arr_mesh.get_surface_count()
			arr_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, st_arr)
			arr_mesh.surface_set_material(surf_idx, b["mat"])

		var out_mi := MeshInstance3D.new()
		out_mi.name = "Mesh_" + String(part_key)
		out_mi.mesh = arr_mesh
		out_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if part_key == "turret":
			turret_pivot.add_child(out_mi)
		elif String(part_key).begins_with("wheel_"):
			var wi := int(String(part_key).substr(6))
			wheel_pivots[wi].add_child(out_mi)
		else:
			body_pivot.add_child(out_mi)
		out_mi.owner = root

	return root

static func _gather_meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		out.append(node as MeshInstance3D)
	for ch in node.get_children():
		_gather_meshes(ch, out)

static func _raw_to_godot(p: Vector3) -> Vector3:
	return Vector3(-p.x * SCALE_M, p.z * SCALE_M, p.y * SCALE_M) + RAW_OFFSET

static func _raw_dir_to_godot(n: Vector3) -> Vector3:
	return Vector3(-n.x, n.z, n.y).normalized()

static func _classify_triangle(rc: Vector3) -> String:
	if rc.z < 995.0 and (rc.x < -2225.0 or rc.x > -345.0):
		var si := 0 if rc.x < -1285.0 else 1
		for ai in 4:
			var dy := rc.y - float(AXLE_Y_RAW[ai])
			var dz := rc.z - 460.2
			if dy * dy + dz * dz < 545.0 * 545.0:
				return "wheel_%d" % (ai * 2 + si)
	if rc.z > 1790.0 and rc.y < 2280.0 and rc.x > -2020.0 and rc.x < -1450.0:
		return "turret"
	return "hull"

static func _tune_material(orig: Material, mat_name: String) -> StandardMaterial3D:
	var sm := StandardMaterial3D.new()
	if orig is StandardMaterial3D:
		sm.albedo_color = (orig as StandardMaterial3D).albedo_color
	sm.cull_mode = BaseMaterial3D.CULL_DISABLED
	if mat_name == "Color_M07":
		sm.albedo_color = Color(0.11, 0.115, 0.12)
		sm.roughness = 0.88
		sm.metallic = 0.04
	elif mat_name == "Color_M06":
		sm.albedo_color = Color(0.19, 0.21, 0.18)
		sm.roughness = 0.45
		sm.metallic = 0.65
	elif mat_name == "Color_C05":
		sm.albedo_color = Color(1.0, 0.65, 0.18)
		sm.emission_enabled = true
		sm.emission = Color(1.0, 0.62, 0.16)
		sm.emission_energy_multiplier = 1.4
	elif mat_name == "material":
		sm.albedo_texture = ProceduralTextures.get_texture("btr_camo")
		sm.albedo_color = Color(0.92, 0.94, 0.88)
		sm.roughness = 0.72
		sm.metallic = 0.16
		sm.uv1_triplanar = true
		sm.uv1_world_triplanar = false
		sm.uv1_scale = Vector3(0.32, 0.32, 0.32)
	else:
		sm.roughness = 0.68
		sm.metallic = 0.22
	return sm
