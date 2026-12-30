extends Node3D
class_name VoxelBuildingSystem

const VOXEL_SIZE := 3.0
# Material strength: wood breaks easily, concrete is heavy, metal barely gives.
const MATERIAL_HP := {"wood": 1.0, "concrete": 2.2, "metal": 4.5}
const MAX_BURNING := 6

const GridCls := preload("res://scripts/core/SpatialHashGrid.gd")
const Cfg := preload("res://scripts/core/GameConfig.gd")

var buildings: Array[Dictionary] = []
var voxels: Array[Dictionary] = []
var _building_grid: SpatialHashGrid = GridCls.new(Cfg.BUILDING_CELL_SIZE)
var _tmp_bids: Array[int] = []
var _mmi: MultiMeshInstance3D = null
var _overlays: Dictionary = {}
var _mm_bal: MultiMeshInstance3D = null
var _mm_dark: MultiMeshInstance3D = null
var _mm_lit: MultiMeshInstance3D = null
var _mm_fire: MultiMeshInstance3D = null
var _effects_ref: Node = null
var _burn_accum := 0.0

func register_building(cx: float, cz: float, w: float, h: float, d: float, base_col: Color, yaw: float = 0.0, material: String = "concrete") -> int:
	var b_id := buildings.size()
	var nx := maxi(2, int(round(w / VOXEL_SIZE)))
	var ny := maxi(2, int(round(h / VOXEL_SIZE)))
	var nz := maxi(2, int(round(d / VOXEL_SIZE)))
	var sx := w / float(nx)
	var sy := h / float(ny)
	var sz := d / float(nz)

	var cell_indices: Array[int] = []
	var grid := {}
	var cy := cos(yaw)
	var syaw := sin(yaw)

	for gy in ny:
		for gx in nx:
			for gz in nz:
				var is_shell := (gx == 0 or gx == nx - 1 or gz == 0 or gz == nz - 1 or gy == ny - 1 or gy == 0)
				if not is_shell:
					continue
				var lx := -w * 0.5 + (float(gx) + 0.5) * sx
				var wy := (float(gy) + 0.5) * sy
				var lz := -d * 0.5 + (float(gz) + 0.5) * sz
				var wx := cx + cy * lx + syaw * lz
				var wz := cz - syaw * lx + cy * lz
				var v_idx := voxels.size()
				var vary := 0.92 + 0.16 * fposmod(sin(float(gx * 37 + gy * 91 + gz * 53 + b_id * 17)) * 43758.5453, 1.0)
				var tint := Color(base_col.r * vary, base_col.g * vary, base_col.b * vary)
				if gy == ny - 1:
					tint = Color(0.48, 0.50, 0.54)
				elif gy == 0:
					tint = base_col.darkened(0.18)
				# Foundation is always concrete; village roofs are metal sheet,
				# city roof slabs stay concrete; walls take the building material.
				var vmat := material
				if gy == 0 and ny > 2:
					vmat = "concrete"
				elif gy == ny - 1 and material == "wood":
					vmat = "metal"
				voxels.append({
					"b_id": b_id, "gx": gx, "gy": gy, "gz": gz,
					"material": vmat, "hp": float(MATERIAL_HP.get(vmat, 2.2)),
					"max_hp": float(MATERIAL_HP.get(vmat, 2.2)),
					"pos": Vector3(wx, wy, wz),
					"scale": Vector3(sx * 0.99, sy * 0.99, sz * 0.99),
					"color": tint,
					"yaw": yaw,
					"alive": true,
				})
				cell_indices.append(v_idx)
				grid[Vector3i(gx, gy, gz)] = v_idx

	buildings.append({
		"id": b_id,
		"cx": cx, "cz": cz, "hw": w * 0.5, "hd": d * 0.5, "h": h, "yaw": yaw,
		"cells": cell_indices, "initial_count": cell_indices.size(),
		"alive_count": cell_indices.size(), "collapsed": false, "grid": grid,
		"material": material, "burning": 0.0, "burn_step": 0.0
	})
	var aabb_hw := absf(cy) * w * 0.5 + absf(syaw) * d * 0.5
	var aabb_hd := absf(syaw) * w * 0.5 + absf(cy) * d * 0.5
	_building_grid.insert_aabb(b_id, cx, cz, aabb_hw, aabb_hd)
	return b_id

func finalize_mesh() -> void:
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	# Plain panel texture with NO baked windows: the facade window grid
	# lives in PanelkiGenerator/MiassCityBuilder overlays, one bay/floor
	# grid, so texture windows can never drift from balconies/AC/shops.
	# Panel tile = 4 panels; scale maps one panel to a 3.4 x 2.7 m bay.
	mat.albedo_texture = ProceduralTextures.get_texture("panel_facade")
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3(1.0 / 13.6, 1.0 / 10.8, 1.0 / 13.6)
	mat.roughness = 0.86
	mat.metallic = 0.04

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = bm
	mm.instance_count = voxels.size()
	for i in voxels.size():
		var v: Dictionary = voxels[i]
		var xf := Transform3D(Basis(Vector3.UP, float(v.get("yaw", 0.0))).scaled(v["scale"]), v["pos"])
		mm.set_instance_transform(i, xf)
		mm.set_instance_color(i, v["color"])

	_mmi = MultiMeshInstance3D.new()
	_mmi.multimesh = mm
	_mmi.material_override = mat
	_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mmi.visibility_range_end = 240.0
	_mmi.custom_aabb = AABB(Vector3(-170.0, -2.0, -130.0), Vector3(340.0, 40.0, 260.0))
	add_child(_mmi)

func bind_overlay_meshes(mm_bal: MultiMeshInstance3D, mm_dark: MultiMeshInstance3D, mm_lit: MultiMeshInstance3D, mm_fire: MultiMeshInstance3D, overlay_map: Dictionary) -> void:
	_mm_bal = mm_bal
	_mm_dark = mm_dark
	_mm_lit = mm_lit
	_mm_fire = mm_fire
	_overlays = overlay_map

static func _to_local(b: Dictionary, x: float, z: float) -> Vector2:
	var yaw := float(b.get("yaw", 0.0))
	var dx := x - float(b["cx"])
	var dz := z - float(b["cz"])
	return Vector2(cos(yaw) * dx - sin(yaw) * dz, sin(yaw) * dx + cos(yaw) * dz)

static func _to_world(b: Dictionary, lx: float, lz: float) -> Vector2:
	var yaw := float(b.get("yaw", 0.0))
	return Vector2(float(b["cx"]) + cos(yaw) * lx + sin(yaw) * lz,
		float(b["cz"]) - sin(yaw) * lx + cos(yaw) * lz)

func is_point_inside_building(x: float, z: float, margin: float) -> bool:
	_building_grid.query_radius(x, z, margin, _tmp_bids)
	for bid in _tmp_bids:
		var b: Dictionary = buildings[bid]
		if b["collapsed"]:
			continue
		var lp := _to_local(b, x, z)
		if absf(lp.x) < float(b["hw"]) + margin and absf(lp.y) < float(b["hd"]) + margin:
			return true
	return false

func resolve_circle_against_buildings(pos: Vector3, radius: float) -> Dictionary:
	var p := pos
	var hit := false
	_building_grid.query_radius(p.x, p.z, radius, _tmp_bids)
	for bid in _tmp_bids:
		var b: Dictionary = buildings[bid]
		if b["collapsed"]:
			continue
		var lp := _to_local(b, p.x, p.z)
		var res := WorldPhysicsManager._push_circle_out_of_box(lp.x, lp.y, radius, 0.0, 0.0, b["hw"], b["hd"])
		if res["hit"]:
			var wp := _to_world(b, float(res["x"]), float(res["z"]))
			p.x = wp.x
			p.z = wp.y
			hit = true
	return {"pos": p, "hit": hit}

func hit_test_point(pt: Vector3) -> bool:
	_building_grid.query_radius(pt.x, pt.z, 0.5, _tmp_bids)
	for bid in _tmp_bids:
		var b: Dictionary = buildings[bid]
		if b["collapsed"]:
			continue
		var lp := _to_local(b, pt.x, pt.z)
		if pt.y <= float(b["h"]) + 0.5 and absf(lp.x) < float(b["hw"]) + 0.4 and absf(lp.y) < float(b["hd"]) + 0.4:
			return true
	return false

func get_occluding_buildings(cam_pos: Vector3, target_pos: Vector3) -> Array[int]:
	var out: Array[int] = []
	var seg_ids: Array[int] = []
	_building_grid.query_segment(cam_pos, target_pos, 4.0, seg_ids)
	var p0 := Vector2(cam_pos.x, cam_pos.z)
	var p1 := Vector2(target_pos.x, target_pos.z)
	var seg := p1 - p0
	var seg_len2 := maxf(0.001, seg.length_squared())
	for bid in seg_ids:
		var b: Dictionary = buildings[bid]
		if bool(b["collapsed"]) or float(b["h"]) < 7.0:
			continue
		var bc := Vector2(float(b["cx"]), float(b["cz"]))
		var t := clampf((bc - p0).dot(seg) / seg_len2, 0.0, 1.0)
		# Only cut away buildings strictly between camera and player
		if t < 0.08 or t > 0.96:
			continue
		var cp := p0 + seg * t
		var pad := 1.8
		var lp := _to_local(b, cp.x, cp.y)
		if absf(lp.x) < float(b["hw"]) + pad and absf(lp.y) < float(b["hd"]) + pad:
			out.append(bid)
	return out

func set_building_cutaway(bid: int, active: bool) -> void:
	if _mmi == null or bid < 0 or bid >= buildings.size():
		return
	var b: Dictionary = buildings[bid]
	if bool(b["collapsed"]):
		return
	var mm := _mmi.multimesh
	var hide_xf := Transform3D(Basis().scaled(Vector3(0.0001, 0.0001, 0.0001)), Vector3(0.0, -100.0, 0.0))
	for v_idx in (b["cells"] as Array):
		var v: Dictionary = voxels[int(v_idx)]
		if not bool(v["alive"]) or int(v["gy"]) <= 1:
			continue
		if active:
			mm.set_instance_transform(int(v_idx), hide_xf)
		else:
			mm.set_instance_transform(int(v_idx), Transform3D(Basis(Vector3.UP, float(v.get("yaw", 0.0))).scaled(v["scale"]), v["pos"]))

func carve_crater(center: Vector3, radius: float, effects: Node, power: float = 4.5) -> void:
	if effects != null:
		_effects_ref = effects
	var search_r := radius + 1.8
	var r2 := search_r * search_r
	var touched_buildings := {}
	_building_grid.query_radius(center.x, center.z, search_r + 1.5, _tmp_bids)
	for bid in _tmp_bids:
		var b: Dictionary = buildings[bid]
		if b["collapsed"]:
			continue
		for idx in (b["cells"] as Array[int]):
			var v: Dictionary = voxels[idx]
			if not v["alive"]:
				continue
			var d2: float = (v["pos"] as Vector3).distance_squared_to(center)
			if d2 > r2:
				continue
			# Damage falls off with distance; material hp decides what breaks.
			# Wood (1.0) flies apart, concrete (2.2) needs a direct hit,
			# metal (4.5) only chips unless artillery lands on it.
			var falloff := clampf(1.15 - sqrt(d2) / search_r, 0.22, 1.15)
			v["hp"] = float(v.get("hp", 2.2)) - power * falloff
			touched_buildings[bid] = true
			if float(v["hp"]) <= 0.0:
				_destroy_voxel(idx, effects, v["pos"])
			else:
				# Visible chip: the voxel darkens as it weakens.
				var frac := clampf(float(v["hp"]) / float(v.get("max_hp", 2.2)), 0.0, 1.0)
				if _mmi != null:
					_mmi.multimesh.set_instance_color(idx, (v["color"] as Color).darkened(0.55 * (1.0 - frac)))
				if effects != null and randf() < 0.4:
					effects.spawn_debris(v["pos"], v["color"], 1)

	for b_id in touched_buildings.keys():
		_maybe_ignite(int(b_id))
		_run_structural_bfs(int(b_id), effects)

func _maybe_ignite(b_id: int) -> void:
	var b: Dictionary = buildings[b_id]
	if bool(b["collapsed"]) or float(b.get("burning", 0.0)) > 0.0:
		return
	var burning_now := 0
	for other in buildings:
		if float(other.get("burning", 0.0)) > 0.0:
			burning_now += 1
	if burning_now >= MAX_BURNING:
		return
	# Wooden village houses catch readily; concrete blocks only sometimes.
	var chance := 0.7 if String(b.get("material", "concrete")) == "wood" else 0.25
	if randf() < chance:
		b["burning"] = 26.0 if chance > 0.5 else 18.0
		b["burn_step"] = 0.0

func _process(delta: float) -> void:
	# Burning buildings: throttled to twice a second, capped count,
	# so fire never becomes the frame-rate problem.
	_burn_accum += delta
	if _burn_accum < 0.5:
		return
	var step := _burn_accum
	_burn_accum = 0.0
	for b in buildings:
		if float(b.get("burning", 0.0)) <= 0.0 or bool(b["collapsed"]):
			continue
		b["burning"] = float(b["burning"]) - step
		var alive_cells: Array[int] = []
		for idx in (b["cells"] as Array[int]):
			if bool(voxels[idx]["alive"]):
				alive_cells.append(idx)
		if alive_cells.is_empty():
			b["burning"] = 0.0
			continue
		if _effects_ref != null and _effects_ref.has_method("spawn_fire"):
			for k in mini(3, alive_cells.size()):
				var fv: Dictionary = voxels[alive_cells[randi() % alive_cells.size()]]
				_effects_ref.spawn_fire((fv["pos"] as Vector3) + Vector3(0, 1.2, 0), 1.5)
		# Fire eats the structure: a few voxels every couple of seconds,
		# then the structural pass drops whatever lost its support.
		b["burn_step"] = float(b.get("burn_step", 0.0)) + step
		if float(b["burn_step"]) >= 2.0:
			b["burn_step"] = 0.0
			var eaten := 0
			var guard := 0
			while eaten < 3 and guard < 24:
				guard += 1
				var idx2: int = alive_cells[randi() % alive_cells.size()]
				var v2: Dictionary = voxels[idx2]
				if not bool(v2["alive"]):
					continue
				if String(v2.get("material", "")) == "metal":
					# Heat warps metal sheet slowly instead of eating it.
					v2["hp"] = float(v2.get("hp", 4.5)) - 1.6
					if float(v2["hp"]) > 0.0:
						continue
				_destroy_voxel(idx2, _effects_ref, v2["pos"])
				eaten += 1
			_run_structural_bfs(int(b["id"]), _effects_ref)
		if float(b["burning"]) <= 0.0:
			# Burnt out: char what is left standing.
			for idx3 in alive_cells:
				if bool(voxels[idx3]["alive"]) and _mmi != null:
					_mmi.multimesh.set_instance_color(idx3, (voxels[idx3]["color"] as Color).darkened(0.7))

func _destroy_voxel(idx: int, effects: Node, pos: Vector3) -> void:
	var v: Dictionary = voxels[idx]
	if not v["alive"]:
		return
	v["alive"] = false
	var b: Dictionary = buildings[int(v["b_id"])]
	b["alive_count"] = maxi(0, int(b["alive_count"]) - 1)
	if _mmi != null:
		_mmi.multimesh.set_instance_transform(idx, Transform3D(Basis().scaled(Vector3(0.0001, 0.0001, 0.0001)), Vector3(0, -50, 0)))
	if effects != null:
		effects.spawn_debris(pos, v["color"], 3)

func _run_structural_bfs(b_id: int, effects: Node) -> void:
	var b: Dictionary = buildings[b_id]
	if b["collapsed"]:
		return
	if float(b["alive_count"]) < float(b["initial_count"]) * 0.36:
		b["collapsed"] = true
		_building_grid.remove(b_id)
		for idx in b["cells"]:
			if voxels[idx]["alive"]:
				_destroy_voxel(idx, effects, voxels[idx]["pos"])
		_hide_building_overlays(b_id)
		var bus := get_node_or_null("/root/EventBus")
		if bus != null:
			bus.emit_signal("building_collapsed", b_id, Vector3(float(b["cx"]), 0.0, float(b["cz"])))
		return

	var grid: Dictionary = b["grid"]
	var visited := {}
	var queue: Array[Vector3i] = []
	for idx in b["cells"]:
		var v: Dictionary = voxels[idx]
		if v["alive"] and int(v["gy"]) == 0:
			var g := Vector3i(v["gx"], v["gy"], v["gz"])
			visited[g] = true
			queue.append(g)

	var head := 0
	var dirs: Array[Vector3i] = [
		Vector3i(1, 0, 0), Vector3i(-1, 0, 0),
		Vector3i(0, 1, 0), Vector3i(0, -1, 0),
		Vector3i(0, 0, 1), Vector3i(0, 0, -1)
	]
	while head < queue.size():
		var cur := queue[head]
		head += 1
		for d in dirs:
			var nb: Vector3i = cur + d
			if visited.has(nb) or not grid.has(nb):
				continue
			var n_idx: int = grid[nb]
			if voxels[n_idx]["alive"]:
				visited[nb] = true
				queue.append(nb)

	var dropped := 0
	for idx in b["cells"]:
		var v: Dictionary = voxels[idx]
		if v["alive"]:
			var g := Vector3i(v["gx"], v["gy"], v["gz"])
			if not visited.has(g):
				_destroy_voxel(idx, effects, v["pos"])
				dropped += 1
	if dropped > 6:
		_hide_building_overlays(b_id)
	# A building that lost almost everything in the drop above must still
	# be marked collapsed, or its invisible box keeps blocking the road.
	if float(b["alive_count"]) < float(b["initial_count"]) * 0.36 and not bool(b["collapsed"]):
		b["collapsed"] = true
		b["burning"] = 0.0
		_building_grid.remove(b_id)
		for idx in b["cells"]:
			if voxels[idx]["alive"]:
				_destroy_voxel(idx, effects, voxels[idx]["pos"])
		_hide_building_overlays(b_id)
		var bus2 := get_node_or_null("/root/EventBus") if is_inside_tree() else null
		if bus2 != null:
			bus2.emit_signal("building_collapsed", b_id, Vector3(float(b["cx"]), 0.0, float(b["cz"])))

func _hide_building_overlays(b_id: int) -> void:
	if not _overlays.has(b_id):
		return
	var ov: Dictionary = _overlays[b_id]
	var hide_xf := Transform3D(Basis().scaled(Vector3(0.0001, 0.0001, 0.0001)), Vector3(0, -50, 0))
	for pair in [[_mm_bal, "bal"], [_mm_dark, "dark"], [_mm_lit, "lit"], [_mm_fire, "fire"]]:
		var mmi: MultiMeshInstance3D = pair[0]
		var arr: Array = ov.get(pair[1], [])
		if mmi != null:
			for i in arr:
				mmi.multimesh.set_instance_transform(int(i), hide_xf)
