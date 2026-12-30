extends RefCounted
class_name UralLandscapeBuilder

## Ural landscape belt + Miass atmosphere layer, built AFTER the
## district builders (base / old town / Mashgorodok / Avtozavod /
## GIS east) so it never touches their layout, collisions or the
## PanelkiGenerator facade grid. Layers:
##   UralLandscape
##     TerrainBelt   - one vertex-coloured mesh ring of sopki /
##                     Ural foothills around the playable rect,
##                     rock (kurumnik) by slope mask, no shader
##     ForestConifer - MultiMesh spruce/pine (canopy+trunk),
##                     INSTANCE_CUSTOM + instance colour variation
##     ForestBirch   - MultiMesh birches at forest edges / roads
##     TvTower       - lattice mast on the dominant northern sopka,
##                     tech hut, fence, dirt track, red beacon
##                     (emission only, no OmniLight, no shadows)
##     PowerLines    - LEP poles + crossarms along the highway
##     PrivateDetail - fences, sheds, garage rows (GSK) in the
##                     private sector / old-town south bank
## GeoJSON archetype classification lives here too (classify()) and
## is used by MiassCityBuilder's east district; the import itself
## (MiassGisData / MiassOldTownData, scale 0.22, OBB yaw) is kept.

static var stats: Dictionary = {}

# Playable rect the belt wraps (base x=-1444 .. GIS east x~430,
# village z=-190 .. old town pond z=360). Inside: flat, below the
# district ground planes; outside: smooth rise to the foothills.
# Flat rect comes from GeoAlign (single alignment source): it
# covers ALL GeoJSON extents incl. GIS east x<=537, z>=-538.
const INNER := GeoAlign.FLAT_RECT
const BELT := 300.0 # belt width beyond INNER, metres
const STEP := 20.0
const TOWER_POS := Vector2(60.0, -330.0) # dominant sopka north of DK

static func classify(area: float, floors: int, tags: String = "") -> String:
	# GeoJSON archetype by OSM tags first, then footprint/floors.
	var t := tags.to_lower()
	if "garage" in t:
		return "garage_row"
	if "fuel" in t or "gas_station" in t:
		return "gas_station"
	if "mall" in t or "department_store" in t:
		return "mall"
	if "shop" in t or "retail" in t or "commercial" in t:
		return "shop"
	if "house" in t or "detached" in t or "cabin" in t:
		return "village_house"
	if floors >= 4 and area >= 90.0:
		return "panel_block"
	if area > 500.0 or (floors <= 2 and area > 90.0):
		return "industrial"
	if floors <= 5 and area > 150.0:
		return "shop"
	if floors <= 2:
		return "village_house"
	return "panel_block"

static func oldtown_archetype(kind: int) -> String:
	match kind % 10:
		0, 1:
			return "village_house"
		2:
			return "panel_block"
		3:
			return "industrial"
	return "village_house"

static func height_at(p: Vector2) -> float:
	# Delegates to the one shared ground-height source so terrain,
	# forest, tower track and LEP spur can never drift apart.
	return GeoAlign.sample_ground_height(p.x, p.y)

static func build(world_root: Node3D) -> Dictionary:
	stats = {"archetypes": {}}
	var group := Node3D.new()
	group.name = "UralLandscape"
	world_root.add_child(group)
	var draw_calls := 0
	draw_calls += _build_terrain(group)
	draw_calls += _build_forest(group)
	draw_calls += _build_tower(group)
	draw_calls += _build_power_lines(group)
	draw_calls += _build_private_detail(group)
	stats["draw_calls"] = draw_calls
	stats["alignment"] = GeoAlign.audit_alignment()
	stats["tower_height"] = height_at(TOWER_POS)
	group.set_meta("ural_stats", stats)
	return {"group": group, "ural_stats": stats}

static func _mat(col: Color, rough: float = 0.95) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	return m

static func _build_terrain(group: Node3D) -> int:
	var x0 := INNER.position.x - BELT
	var x1 := INNER.position.x + INNER.size.x + BELT
	var z0 := INNER.position.y - BELT
	var z1 := INNER.position.y + INNER.size.y + BELT
	var nx := int((x1 - x0) / STEP) + 1
	var nz := int((z1 - z0) / STEP) + 1
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var norms := PackedVector3Array()
	var idx := PackedInt32Array()
	var grass := Color(0.34, 0.44, 0.27)
	var forest := Color(0.16, 0.28, 0.17)
	var rock := Color(0.45, 0.43, 0.41)
	var scree := Color(0.55, 0.50, 0.44)
	for j in nz:
		for i in nx:
			var p := Vector2(x0 + i * STEP, z0 + j * STEP)
			var h := height_at(p)
			verts.append(Vector3(p.x, h, p.y))
			# Slope from finite differences -> rock/kurumnik mask.
			var hx := height_at(p + Vector2(STEP, 0)) - height_at(p - Vector2(STEP, 0))
			var hz := height_at(p + Vector2(0, STEP)) - height_at(p - Vector2(0, STEP))
			var slope := sqrt(hx * hx + hz * hz) / (2.0 * STEP)
			var n := Vector3(-hx / (2.0 * STEP), 1.0, -hz / (2.0 * STEP)).normalized()
			norms.append(n)
			var c := grass.lerp(forest, clampf(h / 26.0, 0.0, 1.0))
			c = c.lerp(scree, clampf((slope - 0.32) * 2.2, 0.0, 0.75))
			c = c.lerp(rock, clampf((slope - 0.55) * 2.4, 0.0, 0.9))
			# Deterministic tonal jitter: no cloned flat colour.
			var jit := 0.92 + 0.16 * fposmod(sin(p.x * 12.9898 + p.y * 78.233) * 43758.5453, 1.0)
			cols.append(Color(c.r * jit, c.g * jit, c.b * jit))
	for j in nz - 1:
		for i in nx - 1:
			var a := j * nx + i
			idx.append_array([a, a + 1, a + nx, a + 1, a + nx + 1, a + nx])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mi := MeshInstance3D.new()
	mi.name = "TerrainBelt"
	mi.mesh = mesh
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 1.0
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(x0, -2, z0), Vector3(x1 - x0, 110, z1 - z0))
	group.add_child(mi)
	stats["terrain_verts"] = verts.size()
	stats["terrain_tris"] = idx.size() / 3
	return 1

static func _mm(parent: Node3D, mesh: Mesh, mat: Material,
		xforms: Array, colors: Array, vis_end: float,
		shadow: bool = false) -> int:
	if xforms.is_empty():
		return 0
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
		mm.set_instance_color(i, colors[i])
		# INSTANCE_CUSTOM: x = seed phase, y = tint strength.
		mm.set_instance_custom_data(i, Color(
			fposmod(float(i) * 0.61803, 1.0), 0.5, 0.0, 0.0))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	# Instance colours reach the shader as COLOR; StandardMaterial
	# only multiplies them in with vertex_color_use_as_albedo.
	var m := mat.duplicate() as StandardMaterial3D
	m.vertex_color_use_as_albedo = true
	mmi.material_override = m
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON \
		if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# No visibility_range_end here: the MultiMesh node sits at the
	# world origin while instances span the whole map, so range
	# culling hid whole layers (garages vanished 430 m from origin
	# even with the camera next to them). One draw call per layer
	# is already the budget; per-instance LOD would need splitting.
	mmi.visibility_range_end = 0.0
	mmi.custom_aabb = AABB(Vector3(-1800, -2, -600), Vector3(2600, 140, 1300))
	parent.add_child(mmi)
	return 1

static func _build_forest(group: Node3D) -> int:
	# Dense spruce/pine on the slopes, birches at edges and along
	# the highway. Deterministic scatter, rejected inside the
	# playable rect so trees never land on roads or houses.
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261230
	var canopy_xf: Array = []
	var canopy_col: Array = []
	var trunk_xf: Array = []
	var trunk_col: Array = []
	var birch_xf: Array = []
	var birch_col: Array = []
	var tries := 0
	while canopy_xf.size() < 2600 and tries < 30000:
		tries += 1
		var p := Vector2(
			rng.randf_range(INNER.position.x - BELT, INNER.position.x + INNER.size.x + BELT),
			rng.randf_range(INNER.position.y - BELT, INNER.position.y + INNER.size.y + BELT))
		var h := height_at(p)
		if h < 1.5 or h > 52.0:
			continue
		var slope := absf(height_at(p + Vector2(10, 0)) - h) / 10.0
		if slope > 0.85 or GeoAlign.mask_blocked(p, 3.0):
			continue
		var s := rng.randf_range(0.8, 1.7)
		var yaw := rng.randf_range(0.0, TAU)
		var basis := Basis(Vector3.UP, yaw).scaled(Vector3(s, s * rng.randf_range(0.9, 1.35), s))
		canopy_xf.append(Transform3D(basis, Vector3(p.x, h + 4.6 * s, p.y)))
		var tint := rng.randf_range(0.75, 1.2)
		canopy_col.append(Color(0.13 * tint, 0.30 * tint, 0.16 * tint))
		trunk_xf.append(Transform3D(
			Basis(Vector3.UP, yaw).scaled(Vector3(s, s, s)),
			Vector3(p.x, h + 1.4 * s, p.y)))
		trunk_col.append(Color(0.30, 0.21, 0.14))
	# Birches: forest edge band just outside the playable rect.
	tries = 0
	while birch_xf.size() < 420 and tries < 12000:
		tries += 1
		var p := Vector2(
			rng.randf_range(INNER.position.x - 90.0, INNER.position.x + INNER.size.x + 90.0),
			rng.randf_range(INNER.position.y - 90.0, INNER.position.y + INNER.size.y + 90.0))
		var h := height_at(p)
		if h < 0.4 or h > 16.0 or GeoAlign.mask_blocked(p, 3.0):
			continue
		var s := rng.randf_range(0.8, 1.4)
		birch_xf.append(Transform3D(
			Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(s, s, s)),
			Vector3(p.x, h + 4.2 * s, p.y)))
		var tint := rng.randf_range(0.8, 1.15)
		birch_col.append(Color(0.42 * tint, 0.58 * tint, 0.30 * tint))
	var cone := CylinderMesh.new()
	cone.top_radius = 0.12
	cone.bottom_radius = 2.1
	cone.height = 7.5
	cone.radial_segments = 7
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.16
	trunk.bottom_radius = 0.26
	trunk.height = 3.0
	trunk.radial_segments = 6
	var lobe := SphereMesh.new()
	lobe.radius = 2.0
	lobe.height = 4.6
	lobe.radial_segments = 8
	lobe.rings = 5
	var leaf_mat := _mat(Color.WHITE)
	leaf_mat.vertex_color_use_as_albedo = false
	var dc := 0
	# Instance colour tints the white albedo (use_colors).
	dc += _mm(group, cone, leaf_mat, canopy_xf, canopy_col, 520.0)
	dc += _mm(group, trunk, _mat(Color.WHITE), trunk_xf, trunk_col, 420.0)
	dc += _mm(group, lobe, leaf_mat, birch_xf, birch_col, 420.0)
	stats["forest_conifers"] = canopy_xf.size()
	stats["forest_birches"] = birch_xf.size()
	return dc

static func _box(parent: Node3D, pos: Vector3, size: Vector3,
		mat: Material, yaw: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation.y = yaw
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

static func _build_tower(group: Node3D) -> int:
	# Lattice TV mast on the dominant sopka north of the DK district:
	# 4 legs converging, 3 cross-brace rings, antenna spike, tech
	# hut, fence, dirt track down the slope, red beacon (emission).
	var tower := Node3D.new()
	tower.name = "TvTower"
	var base_h := height_at(TOWER_POS)
	tower.position = Vector3(TOWER_POS.x, base_h, TOWER_POS.y)
	group.add_child(tower)
	var steel := _mat(Color(0.42, 0.44, 0.47), 0.55)
	var rust := _mat(Color(0.48, 0.30, 0.20), 0.8)
	var dc := 0
	var leg_xf: Array = []
	var leg_col: Array = []
	var brace_xf: Array = []
	var brace_col: Array = []
	var mast_h := 46.0
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var foot := Vector3(sx * 5.5, 0.0, sz * 5.5)
			var top := Vector3(sx * 0.9, mast_h, sz * 0.9)
			var mid := (foot + top) * 0.5
			var dir := (top - foot).normalized()
			var axis := Vector3.UP.cross(dir).normalized()
			var basis := Basis(axis, Vector3.UP.angle_to(dir))
			leg_xf.append(Transform3D(
				basis * Basis.from_scale(Vector3(0.34, foot.distance_to(top), 0.34)), mid))
			leg_col.append(Color(0.42, 0.44, 0.47))
	for ring in 4:
		var t := float(ring + 1) / 5.0
		var half := lerpf(5.5, 0.9, t)
		var y := mast_h * t
		for side in 4:
			var yaw := float(side) * PI * 0.5
			var off := Vector3(sin(yaw), 0, cos(yaw)) * half
			brace_xf.append(Transform3D(
				Basis(Vector3.UP, yaw).scaled(Vector3(half * 2.0, 0.22, 0.22)),
				Vector3(off.x, y, off.z)))
			brace_col.append(Color(0.48, 0.30, 0.20))
	var unit := BoxMesh.new()
	unit.size = Vector3.ONE
	dc += _mm(tower, unit, _mat(Color.WHITE, 0.6), leg_xf, leg_col, 900.0)
	dc += _mm(tower, unit, _mat(Color.WHITE, 0.8), brace_xf, brace_col, 900.0)
	# Antenna spike + beacon.
	var spike := CylinderMesh.new()
	spike.top_radius = 0.06
	spike.bottom_radius = 0.22
	spike.height = 14.0
	spike.radial_segments = 6
	var spike_mi := MeshInstance3D.new()
	spike_mi.mesh = spike
	spike_mi.material_override = steel
	spike_mi.position = Vector3(0, mast_h + 7.0, 0)
	spike_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tower.add_child(spike_mi)
	dc += 1
	var beacon_mat := StandardMaterial3D.new()
	beacon_mat.albedo_color = Color(0.9, 0.12, 0.10)
	beacon_mat.emission_enabled = true
	beacon_mat.emission = Color(1.0, 0.10, 0.08)
	beacon_mat.emission_energy_multiplier = 2.4
	var beacon := SphereMesh.new()
	beacon.radius = 0.55
	beacon.height = 1.1
	beacon.radial_segments = 8
	beacon.rings = 5
	var beacon_mi := MeshInstance3D.new()
	beacon_mi.mesh = beacon
	beacon_mi.material_override = beacon_mat
	beacon_mi.position = Vector3(0, mast_h + 13.6, 0)
	beacon_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tower.add_child(beacon_mi)
	dc += 1
	# Tech hut, fence, dirt track down toward the city.
	_box(tower, Vector3(8.5, 1.6, 3.0), Vector3(6.0, 3.2, 4.0),
		_mat(Color(0.62, 0.60, 0.55), 0.9))
	_box(tower, Vector3(8.5, 3.35, 3.0), Vector3(6.5, 0.3, 4.5), rust)
	dc += 2
	var fence_xf: Array = []
	var fence_col: Array = []
	for i in 28:
		var a := float(i) / 28.0 * TAU
		fence_xf.append(Transform3D(Basis(Vector3.UP, -a),
			Vector3(sin(a) * 13.0, 0.9, cos(a) * 13.0)))
		fence_col.append(Color(0.50, 0.52, 0.54))
	var fence_mesh := BoxMesh.new()
	fence_mesh.size = Vector3(2.8, 1.8, 0.08)
	dc += _mm(tower, fence_mesh, _mat(Color.WHITE, 0.7), fence_xf, fence_col, 500.0)
	# Track: flat dirt strips stepping down the south slope, one MM.
	var track_xf: Array = []
	var track_col: Array = []
	for i in 9:
		var p := TOWER_POS + Vector2(6.0 * sin(float(i) * 0.7), 16.0 + i * 15.0)
		track_xf.append(Transform3D(
			Basis(Vector3.UP, 0.12 * sin(float(i))).scaled(Vector3(4.2, 0.18, 16.0)),
			Vector3(p.x, height_at(p) + 0.12, p.y)))
		track_col.append(Color(0.45, 0.38, 0.29))
	dc += _mm(group, unit, _mat(Color.WHITE, 1.0), track_xf, track_col, 600.0)
	stats["tower_mast_h"] = mast_h + 14.0
	return dc

static func _build_power_lines(group: Node3D) -> int:
	# LEP poles along the highway south side + a spur to the tower.
	var pole_xf: Array = []
	var pole_col: Array = []
	var arm_xf: Array = []
	var arm_col: Array = []
	var x := -1320.0
	while x <= 160.0:
		pole_xf.append(Transform3D(Basis(), Vector3(x, 4.5, -16.0)))
		pole_col.append(Color(0.36, 0.30, 0.24))
		arm_xf.append(Transform3D(Basis(), Vector3(x, 8.6, -16.0)))
		arm_col.append(Color(0.30, 0.26, 0.22))
		x += 46.0
	for i in 7:
		var p := Vector2(120.0 - i * 9.0, -150.0 - i * 26.0)
		var h := height_at(p)
		pole_xf.append(Transform3D(Basis(), Vector3(p.x, h + 4.5, p.y)))
		pole_col.append(Color(0.36, 0.30, 0.24))
		arm_xf.append(Transform3D(Basis(), Vector3(p.x, h + 8.6, p.y)))
		arm_col.append(Color(0.30, 0.26, 0.22))
	var pole := CylinderMesh.new()
	pole.top_radius = 0.14
	pole.bottom_radius = 0.20
	pole.height = 9.0
	pole.radial_segments = 6
	var arm := BoxMesh.new()
	arm.size = Vector3(0.18, 0.18, 3.4)
	var dc := 0
	dc += _mm(group, pole, _mat(Color.WHITE, 0.9), pole_xf, pole_col, 380.0)
	dc += _mm(group, arm, _mat(Color.WHITE, 0.9), arm_xf, arm_col, 380.0)
	stats["lep_poles"] = pole_xf.size()
	return dc

static func _build_private_detail(group: Node3D) -> int:
	# Private-sector dressing where the map is empty of gameplay:
	# fence lines + sheds on the old-town south bank, a GSK garage
	# row east of the river. All MultiMesh, no collision (decor).
	var fence_xf: Array = []
	var fence_col: Array = []
	var shed_xf: Array = []
	var shed_col: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	# South bank plots: fence rectangles with a shed in each.
	for plot in 14:
		var cx := -700.0 + plot * 19.0
		var cz := 348.0 + (plot % 2) * 14.0
		for seg in 8:
			var t := float(seg) / 8.0
			fence_xf.append(Transform3D(Basis(),
				Vector3(cx - 8.0 + t * 16.0, 0.75, cz - 6.0)))
			fence_col.append(Color(0.45, 0.36, 0.26))
			fence_xf.append(Transform3D(Basis(),
				Vector3(cx - 8.0 + t * 16.0, 0.75, cz + 6.0)))
			fence_col.append(Color(0.40, 0.42, 0.38))
		shed_xf.append(Transform3D(
			Basis(Vector3.UP, rng.randf_range(-0.15, 0.15)),
			Vector3(cx + rng.randf_range(-4.0, 4.0), 1.25, cz)))
		var c: Color = [Color(0.50, 0.38, 0.26), Color(0.42, 0.46, 0.44),
			Color(0.55, 0.42, 0.30)][plot % 3]
		shed_col.append(c)
	# GSK garage rows east of the river, two ranks facing each
	# other. Plot verified empty against GeoJSON masks: the old
	# spot (196,-92) put 15/32 garages inside GIS buildings.
	var garage_xf: Array = []
	var garage_col: Array = []
	for i in 16:
		for rank in 2:
			garage_xf.append(Transform3D(Basis(),
				Vector3(210.0 + i * 6.4, 1.35, 225.0 + rank * 11.0)))
			garage_col.append([Color(0.52, 0.54, 0.55),
				Color(0.46, 0.50, 0.52), Color(0.58, 0.52, 0.44)][i % 3])
	var fence_mesh := BoxMesh.new()
	fence_mesh.size = Vector3(2.1, 1.5, 0.09)
	var shed_mesh := BoxMesh.new()
	shed_mesh.size = Vector3(3.6, 2.5, 2.8)
	var garage_mesh := BoxMesh.new()
	garage_mesh.size = Vector3(6.0, 2.7, 3.6)
	var dc := 0
	dc += _mm(group, fence_mesh, _mat(Color.WHITE, 0.95), fence_xf, fence_col, 300.0)
	dc += _mm(group, shed_mesh, _mat(Color.WHITE, 0.95), shed_xf, shed_col, 300.0)
	dc += _mm(group, garage_mesh, _mat(Color.WHITE, 0.8), garage_xf, garage_col, 340.0)
	stats["private_fences"] = fence_xf.size()
	stats["private_sheds"] = shed_xf.size()
	stats["garages"] = garage_xf.size()
	return dc
