extends RefCounted
class_name ExternalAssetLoader

const AssetReg := preload("res://scripts/core/AssetRegistry.gd")

static func load_texture(res_path: String) -> Texture2D:
	return AssetReg.load_texture(res_path)

static func make_road_material(kind: String, fallback_key: String, uv_scale: Vector2 = Vector2.ONE, roughness: float = 0.78) -> StandardMaterial3D:
	var path := ""
	var norm_path := ""
	match kind:
		"road_main":
			path = "res://textures/external/road_main.jpg"
			norm_path = "res://textures/external/road_main_normal.jpg"
		"road_2x2":
			path = "res://textures/external/road_2x2.jpg"
			norm_path = "res://textures/external/road_2x2_normal.jpg"
		"road_yard":
			path = "res://textures/external/road_yard.jpg"
		"grass_real":
			path = "res://textures/external/grass_real.jpg"
		"curb_real":
			path = "res://textures/external/curb_real.jpg"
	var tex := load_texture(path) if path != "" else null
	if tex == null:
		return ProceduralTextures.make_material(fallback_key, Color.WHITE, roughness, 0.03, uv_scale)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.albedo_color = Color.WHITE
	mat.roughness = roughness
	mat.metallic = 0.03
	if uv_scale != Vector2.ONE:
		mat.uv1_scale = Vector3(uv_scale.x, uv_scale.y, 1.0)
	if norm_path != "":
		var ntex := load_texture(norm_path)
		if ntex != null:
			mat.normal_enabled = true
			mat.normal_texture = ntex
			mat.normal_scale = 0.55
	return mat

static func _load_glb_entry(res_path: String) -> Dictionary:
	return AssetReg.get_glb_entry(res_path, Callable(ExternalAssetLoader, "_compute_local_aabb"))

static func instantiate_normalized(res_path: String, target_size: float, fit_mode: String = "max_xz", auto_yaw_longest_z: bool = false, extra_yaw_deg: float = 0.0) -> Node3D:
	var meta := _load_glb_entry(res_path)
	if meta.is_empty():
		return null
	var proto: Node3D = meta["scene"]
	if proto == null or not is_instance_valid(proto):
		return null
	var inst := proto.duplicate(Node.DUPLICATE_SCRIPTS | Node.DUPLICATE_GROUPS | Node.DUPLICATE_SIGNALS) as Node3D
	if inst == null:
		return null
	AssetReg.note_glb_instance()
	return _wrap_normalized(inst, meta["aabb"] as AABB, target_size, fit_mode, auto_yaw_longest_z, extra_yaw_deg)

# Reuses a single parsed GLB / cached PackedScene for animated/rigged characters.
# Prefers PackedScene.instantiate() over off-tree Node.duplicate() to preserve Skeleton3D, Skin, and AnimationPlayer bindings.
static func instantiate_rigged_cached(res_path: String, target_size: float, fit_mode: String = "height", extra_yaw_deg: float = 0.0) -> Node3D:
	var meta := _load_glb_entry(res_path)
	if meta.is_empty():
		return null
	var inst: Node3D = null
	var packed_val: Variant = meta.get("packed", null)
	if packed_val is PackedScene:
		var pi := (packed_val as PackedScene).instantiate()
		if pi is Node3D:
			inst = pi as Node3D
		elif pi != null:
			pi.queue_free()
	if inst == null:
		var proto: Node3D = meta["scene"]
		if proto == null or not is_instance_valid(proto):
			return null
		inst = proto.duplicate(Node.DUPLICATE_SIGNALS | Node.DUPLICATE_GROUPS | Node.DUPLICATE_SCRIPTS) as Node3D
	if inst == null:
		return null
	_ensure_rigged_bindings(inst)
	AssetReg.note_glb_instance()
	return _wrap_normalized(inst, meta["aabb"] as AABB, target_size, fit_mode, false, extra_yaw_deg)

static func _ensure_rigged_bindings(root: Node) -> void:
	var first_skel := _find_first_skeleton(root)
	_fix_skinned_meshes(root, first_skel)

static func _find_first_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for ch in node.get_children():
		var found := _find_first_skeleton(ch)
		if found != null:
			return found
	return null

static func _fix_skinned_meshes(node: Node, fallback_skel: Skeleton3D) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.skin != null:
			var cur_skel := mi.get_node_or_null(mi.skeleton) if mi.skeleton != NodePath("") else null
			if not (cur_skel is Skeleton3D) and fallback_skel != null:
				mi.skeleton = mi.get_path_to(fallback_skel)
			mi.extra_cull_margin = maxf(mi.extra_cull_margin, 2.5)
	for ch in node.get_children():
		_fix_skinned_meshes(ch, fallback_skel)

# Backwards-compatible alias routed through the single-parse cache.
static func instantiate_fresh_normalized(res_path: String, target_size: float, fit_mode: String = "height", extra_yaw_deg: float = 0.0) -> Node3D:
	return instantiate_rigged_cached(res_path, target_size, fit_mode, extra_yaw_deg)

static func _wrap_normalized(inst: Node3D, bounds: AABB, target_size: float, fit_mode: String, auto_yaw_longest_z: bool, extra_yaw_deg: float) -> Node3D:
	var sz := bounds.size
	var ref_dim := 1.0
	if fit_mode == "height":
		ref_dim = maxf(0.001, sz.y)
	elif fit_mode == "width_x":
		ref_dim = maxf(0.001, sz.x)
	else:
		ref_dim = maxf(0.001, maxf(sz.x, sz.z))
	var sc := target_size / ref_dim

	var pivot := Node3D.new()
	var center := bounds.position + sz * 0.5
	inst.scale = Vector3(sc, sc, sc)
	inst.position = Vector3(-center.x * sc, -bounds.position.y * sc, -center.z * sc)

	var inner := Node3D.new()
	inner.add_child(inst)
	var yaw_deg := extra_yaw_deg
	if auto_yaw_longest_z and sz.x > sz.z:
		yaw_deg += 90.0
	if absf(yaw_deg) > 0.01:
		inner.rotation_degrees.y = yaw_deg
	pivot.add_child(inner)
	return pivot

static func find_animation_player(root: Node) -> AnimationPlayer:
	if root == null:
		return null
	if root is AnimationPlayer:
		return root as AnimationPlayer
	for ch in root.get_children():
		var found := find_animation_player(ch)
		if found != null:
			return found
	return null

static func tint_meshes(root: Node, tint: Color, darken: float = 0.0) -> void:
	if root == null:
		return
	if root is MeshInstance3D:
		var mi := root as MeshInstance3D
		var mesh := mi.mesh
		if mesh != null:
			for si in mesh.get_surface_count():
				var base_mat := mi.get_active_material(si)
				if base_mat is StandardMaterial3D:
					var dup := (base_mat as StandardMaterial3D).duplicate() as StandardMaterial3D
					var c := dup.albedo_color * tint
					if darken > 0.0:
						c = c.darkened(darken)
					dup.albedo_color = c
					mi.set_surface_override_material(si, dup)
	for ch in root.get_children():
		tint_meshes(ch, tint, darken)

static func _compute_local_aabb(root: Node3D) -> AABB:
	var state := {"init": false, "min": Vector3.ZERO, "max": Vector3.ZERO}
	_accum_aabb(root, root, Transform3D.IDENTITY, state)
	if not bool(state["init"]):
		return AABB(Vector3(-0.5, 0.0, -0.5), Vector3(1.0, 1.0, 1.0))
	var mn: Vector3 = state["min"]
	var mx: Vector3 = state["max"]
	return AABB(mn, mx - mn)

static func _expand_aabb_point(state: Dictionary, p: Vector3) -> void:
	if not bool(state["init"]):
		state["init"] = true
		state["min"] = p
		state["max"] = p
	else:
		var mn: Vector3 = state["min"]
		var mx: Vector3 = state["max"]
		mn.x = minf(mn.x, p.x); mn.y = minf(mn.y, p.y); mn.z = minf(mn.z, p.z)
		mx.x = maxf(mx.x, p.x); mx.y = maxf(mx.y, p.y); mx.z = maxf(mx.z, p.z)
		state["min"] = mn
		state["max"] = mx

static func _get_transform_rel_to(root: Node, target: Node) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = target
	while cur != null and cur != root:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf

static func _accum_skinned_aabb(root: Node3D, mi: MeshInstance3D, skel: Skeleton3D, state: Dictionary) -> bool:
	var skin := mi.skin
	var mesh := mi.mesh
	if skin == null or skel == null or mesh == null:
		return false
	var skel_rel := _get_transform_rel_to(root, skel)
	var bind_cnt := skin.get_bind_count()
	var bone_cnt := skel.get_bone_count()
	if bind_cnt <= 0 or bone_cnt <= 0:
		return false
	var bone_mats: Array[Transform3D] = []
	bone_mats.resize(bind_cnt)
	for bi in bind_cnt:
		var bname := skin.get_bind_name(bi)
		var bidx := skel.find_bone(bname) if bname != &"" else -1
		if bidx < 0:
			bidx = skin.get_bind_bone(bi)
		if bidx >= 0 and bidx < bone_cnt:
			bone_mats[bi] = skel_rel * skel.get_bone_global_rest(bidx) * skin.get_bind_pose(bi)
		else:
			bone_mats[bi] = skel_rel
	var found_any := false
	for si in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(si)
		if arrays.size() <= Mesh.ARRAY_WEIGHTS:
			continue
		var verts_v: Variant = arrays[Mesh.ARRAY_VERTEX]
		var bones_v: Variant = arrays[Mesh.ARRAY_BONES]
		var weights_v: Variant = arrays[Mesh.ARRAY_WEIGHTS]
		if not (verts_v is PackedVector3Array) or not (bones_v is PackedInt32Array) or not (weights_v is PackedFloat32Array):
			continue
		var verts := verts_v as PackedVector3Array
		var bones := bones_v as PackedInt32Array
		var weights := weights_v as PackedFloat32Array
		var vcnt := verts.size()
		if vcnt == 0 or bones.size() < vcnt or weights.size() < vcnt:
			continue
		var stride := int(bones.size() / vcnt)
		if stride <= 0 or weights.size() < vcnt * stride:
			continue
		for vi in vcnt:
			var v := verts[vi]
			var skinned := Vector3.ZERO
			var w_sum := 0.0
			var base := vi * stride
			for k in stride:
				var w := weights[base + k]
				if w <= 0.0001:
					continue
				var bi := bones[base + k]
				if bi >= 0 and bi < bind_cnt:
					skinned += (bone_mats[bi] * v) * w
					w_sum += w
			if w_sum > 0.0001:
				_expand_aabb_point(state, skinned / w_sum)
			else:
				_expand_aabb_point(state, skel_rel * v)
			found_any = true
	return found_any

static func _accum_aabb(root: Node3D, node: Node, parent_xf: Transform3D, state: Dictionary) -> void:
	var cur_xf := parent_xf
	if node is Node3D:
		cur_xf = parent_xf * (node as Node3D).transform
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			# For glTF skinned meshes, raw vertices live in skin/bind space rather than node-local space;
			# multiplying by cur_xf double-applies parent offsets and displaces models far from their shadow.
			if mi.skin != null:
				var skel_node := mi.get_node_or_null(mi.skeleton) if mi.skeleton != NodePath("") else null
				var skel := skel_node as Skeleton3D if skel_node is Skeleton3D else _find_first_skeleton(root)
				if not _accum_skinned_aabb(root, mi, skel, state):
					var sa := mi.mesh.get_aabb()
					_expand_aabb_point(state, sa.position)
					_expand_aabb_point(state, sa.position + sa.size)
			else:
				var a := mi.mesh.get_aabb()
				for ix in 2:
					for iy in 2:
						for iz in 2:
							var corner := Vector3(
								a.position.x + (a.size.x if ix == 1 else 0.0),
								a.position.y + (a.size.y if iy == 1 else 0.0),
								a.position.z + (a.size.z if iz == 1 else 0.0)
							)
							_expand_aabb_point(state, cur_xf * corner)
	for ch in node.get_children():
		_accum_aabb(root, ch, cur_xf, state)
