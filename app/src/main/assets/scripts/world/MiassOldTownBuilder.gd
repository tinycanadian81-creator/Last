extends RefCounted
class_name MiassOldTownBuilder

## Stary Gorod (old town) of Miass, real OSM layout (MiassOldTownData),
## placed north of the highway right after the military base: district
## west edge x=-700 (~700 m from the base spawn), Stary Sobor village
## stays untouched on the opposite side of the highway (z<0).
## Entrance: turnoff at x=-720 -> connector road -> ul. Sverdlova ->
## Proletarskaya / Lenina. Same approach as the GIS district across the
## river: buildings and roads are MultiMeshes with world-triplanar
## facades, visibility_range_end 340, roads cast no shadows.
## House kinds 0..3 are separate MultiMeshes so Sasha's house .glb
## models can later replace a whole kind without touching the layout,
## roads or collisions (data stays the single source of truth).

const ENTRY_X := -720.0
const PROLETARSKAYA_POINT := Vector2(-568.0, 140.0)
const DISTRICT_RECT := Rect2(-730.0, 0.0, 320.0, 310.0)
# One level datum for the whole district (audited 29 Dec): river and
# pond water share one flat surface, banks sit just above it, road
# and bridge decks share one top so bridge entries have zero step.
const WATER_TOP_Y := 0.10
const BANK_TOP_Y := 0.12
const ROAD_TOP_Y := 0.19
const DECK_TOP_Y := 0.19
const PIER_TOP_Y := 0.07
const RAIL_THICKNESS := 0.22
# Road setback: OSM footprints at 0.22 scale sit closer to the
# centrelines than our drivable road widths (3.4-6 m) allow, and
# kind<=1 houses were inflated x1.3 on top: 512 of 861 rendered
# footprints overlapped the asphalt. fitted_building() nudges the
# centre away from the worst road (<=3 m) and shrinks the footprint
# (floor 0.55) until the OBB clears road half-width + 0.35 m
# sidewalk. GeoJSON data itself is untouched.
const ROAD_SETBACK := 0.35
static var _fit_cache: Dictionary = {}
static var fit_stats: Dictionary = {}

static func fitted_building(idx: int, b: Array) -> Dictionary:
	if _fit_cache.has(idx):
		return _fit_cache[idx]
	var centre := Vector2(float(b[0]), float(b[1]))
	var w := float(b[2])
	var dep := float(b[3])
	var a := deg_to_rad(float(b[4]))
	var u := Vector2(cos(a), sin(a))
	var v := Vector2(-sin(a), cos(a))
	var s := 1.0
	var shift := 0.0
	var residual := 0.0
	for iter in 6:
		var worst_pen := 0.0
		var worst_dir := Vector2.ZERO
		var worst_ext := 0.0
		for r in MiassOldTownData.ROADS:
			var ra := Vector2(float(r[0]), float(r[1]))
			var rc := Vector2(float(r[2]), float(r[3]))
			if absf(ra.x - centre.x) > 50.0 and absf(rc.x - centre.x) > 50.0:
				continue
			var ab := rc - ra
			var t := 0.0
			if ab.length_squared() > 0.0001:
				t = clampf((centre - ra).dot(ab) / ab.length_squared(), 0.0, 1.0)
			var closest := ra + ab * t
			var away := centre - closest
			var dist := away.length()
			if dist < 0.0001:
				away = Vector2(-ab.y, ab.x).normalized()
				dist = 0.0
			else:
				away /= dist
			var ext := (absf(u.dot(away)) * w * 0.5
				+ absf(v.dot(away)) * dep * 0.5) * s
			var pen := ext - (dist - float(r[4]) * 0.5 - ROAD_SETBACK)
			if pen > worst_pen:
				worst_pen = pen
				worst_dir = away
				worst_ext = ext
		residual = worst_pen
		if worst_pen <= 0.0:
			break
		var move := clampf(minf(worst_pen * 0.7, 2.0), 0.0, 3.0 - shift)
		centre += worst_dir * move
		shift += move
		var rem := worst_pen - move
		if rem > 0.0 and worst_ext > 0.0:
			s = maxf(0.55, s * (worst_ext - rem) / worst_ext)
	var out := {"centre": centre, "w": w * s, "dep": dep * s,
		"scale": s, "shift": shift, "residual": residual}
	_fit_cache[idx] = out
	return out

static func build(world_root: Node3D, physics: Node, foliage: Node = null) -> Dictionary:
	var group := Node3D.new()
	group.name = "MiassOldTownDistrict"
	world_root.add_child(group)

	var grass_mat := ExternalAssetLoader.make_road_material("grass_real", "grass", Vector2(10.0, 10.0), 0.92)
	var asphalt_mat := ExternalAssetLoader.make_road_material("road_yard", "asphalt", Vector2(16.0, 10.0), 0.84)
	# District ground and far bank south of the pond shore.
	_add_box(group, Vector3(-570.0, 0.02, 138.0), Vector3(300.0, 0.08, 268.0), grass_mat, false)
	_add_box(group, Vector3(-570.0, 0.0, 326.0), Vector3(340.0, 0.1, 22.0), grass_mat, false)
	# Real Miass river along its OSM centreline + city pond polygon,
	# same living-water shader as the river east of the DK district.
	_build_river_pond(group)
	_build_bridges(group)
	# Entrance connector: highway turnoff -> Sverdlova as one gentle
	# ramp, top flush with the highway deck (y=0.05) at z=-3 and with
	# the district roads (ROAD_TOP_Y) at z=171, then east box flush
	# with Sverdlova. No step at either end (audited 29 Dec: the old
	# flat connector sat 0.10 above the highway and 0.04 below the
	# district roads).
	var ramp := _add_box(group, Vector3(ENTRY_X, 0.06, 84.0), Vector3(10.0, 0.12, 174.0), asphalt_mat, false)
	ramp.rotation.x = -atan2(ROAD_TOP_Y - 0.05, 174.0)
	_add_box(group, Vector3(-704.0, ROAD_TOP_Y - 0.06, 168.0), Vector3(42.0, 0.12, 9.0), asphalt_mat, false)

	var road_stats := _build_roads(group)
	group.set_meta("oldtown_junction_patches", int(road_stats["junction_patches"]))
	group.set_meta("oldtown_gap_links", int(road_stats["gap_links"]))
	_build_buildings(group, physics)
	var tree_positions := _plant_trees(foliage)
	group.set_meta("oldtown_trees", tree_positions.size())
	group.set_meta("oldtown_tree_positions", tree_positions)
	group.set_meta("oldtown_bridges", MiassOldTownData.BRIDGES.size())
	return {
		"group": group,
		"oldtown_entry": Vector3(ENTRY_X, 0.0, 0.0),
		"oldtown_proletarskaya": Vector3(PROLETARSKAYA_POINT.x, 0.0, PROLETARSKAYA_POINT.y),
		"oldtown_buildings": MiassOldTownData.BUILDINGS.size(),
		"oldtown_roads": MiassOldTownData.ROADS.size(),
		"oldtown_bridges": MiassOldTownData.BRIDGES.size(),
		"oldtown_trees": tree_positions.size(),
	}

const WATER_SHADER := """
shader_type spatial;
render_mode blend_mix, depth_prepass_alpha, cull_disabled;
uniform float edge_mode : hint_range(0.0, 1.0) = 1.0;
uniform vec2 uv_scale = vec2(1.0);
void fragment() {
	vec2 uv = UV * uv_scale;
	// UV in metres (river: along/across, pond: world xz).
	float w1 = sin(uv.x * 0.55 + TIME * 1.35) + sin(uv.y * 0.85 - TIME * 1.8);
	float w2 = sin((uv.x + uv.y) * 1.7 - TIME * 2.6);
	float ripple = w1 * 0.32 + w2 * 0.18;
	// Depth fake: dark channel centre, pale shallows + foam line
	// at the banks (river only; pond has no across coordinate).
	float across = clamp(abs(uv.y) / 5.5, 0.0, 1.0);
	float depth = mix(0.72, 1.0 - across * across, edge_mode);
	vec3 deep = vec3(0.055, 0.190, 0.270);
	vec3 shallow = vec3(0.220, 0.420, 0.480);
	vec3 col = mix(shallow, deep, depth);
	col += vec3(0.020, 0.030, 0.032) * ripple;
	float foam = smoothstep(0.90, 0.995, across) * edge_mode
		* (0.55 + 0.45 * sin(uv.x * 2.3 + TIME * 2.2));
	col = mix(col, vec3(0.62, 0.68, 0.66), clamp(foam, 0.0, 1.0) * 0.55);
	ALBEDO = col;
	ALPHA = mix(0.94, 0.86, depth);
	ROUGHNESS = 0.16;
	SPECULAR = 0.65;
	// Perturbed normal (view space) so sun glints move like water
	// in both Compatibility and Mobile; amplitude stays small so
	// no sparkle-dot noise at distance.
	NORMAL = normalize(NORMAL + vec3(
		sin(uv.x * 1.9 + TIME * 2.0) * 0.045,
		cos(uv.y * 2.4 - TIME * 1.7) * 0.045, 0.0));
}
"""

static func _water_material(edge_mode: float = 1.0) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = WATER_SHADER
	var sm := ShaderMaterial.new()
	sm.shader = sh
	sm.set_shader_parameter("edge_mode", edge_mode)
	return sm

static func _build_river_pond(group: Node3D) -> void:
	# River as ONE continuous ribbon mesh along the real OSM
	# centreline (miter joints, no segment boxes fanning at bends),
	# dirt bank strips along both edges, city pond as one shore
	# polygon. River and pond share WATER_TOP_Y and the ribbon
	# starts inside the pond polygon, so the join is continuous.
	# Water stays below road/bridge decks (ROAD_TOP_Y).
	var pts: Array[Vector2] = []
	for q in MiassOldTownData.RIVER:
		pts.append(Vector2(float(q[0]), float(q[1])))
	var bank_mat := ProceduralTextures.make_material("dirt", Color(0.58, 0.52, 0.40), 0.95)
	bank_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	# Sloped banks: inner edge meets the water at WATER_TOP_Y,
	# outer edge rises to 0.18 (just under road decks 0.19) --
	# no flat strip floating 0.02 over the water with a hard step.
	_add_bank_slope(group, pts, -1.0, bank_mat)
	_add_bank_slope(group, pts, 1.0, bank_mat)
	_add_ribbon(group, pts, 5.5, WATER_TOP_Y, _water_material(1.0), 0.0)
	var poly := PackedVector2Array()
	for q in MiassOldTownData.POND:
		poly.append(Vector2(float(q[0]), float(q[1])))
	_add_water_polygon(group, poly, WATER_TOP_Y)

static func _add_ribbon(group: Node3D, pts: Array[Vector2], half_width: float, y: float, mat: Material, offset: float) -> void:
	# Flat triangulated strip with miter joints: one smooth surface
	# at height y, UV.x = metres along the river, UV.y = across.
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var normals := PackedVector3Array()
	var dist := 0.0
	for i in pts.size():
		var dir := Vector2.ZERO
		if i > 0:
			dir += (pts[i] - pts[i - 1]).normalized()
			dist += pts[i].distance_to(pts[i - 1])
		if i < pts.size() - 1:
			dir += (pts[i + 1] - pts[i]).normalized()
		dir = dir.normalized()
		var side := Vector2(-dir.y, dir.x)
		var centre: Vector2 = pts[i] + side * offset
		var left: Vector2 = centre - side * half_width
		var right: Vector2 = centre + side * half_width
		verts.append(Vector3(left.x, y, left.y))
		verts.append(Vector3(right.x, y, right.y))
		uvs.append(Vector2(dist, -half_width))
		uvs.append(Vector2(dist, half_width))
		normals.append(Vector3.UP)
		normals.append(Vector3.UP)
	var idx := PackedInt32Array()
	for i in pts.size() - 1:
		var a := i * 2
		idx.append_array([a, a + 1, a + 2, a + 1, a + 3, a + 2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 420.0
	mi.custom_aabb = AABB(Vector3(-790.0, -2.0, -90.0), Vector3(380.0, 10.0, 430.0))
	group.add_child(mi)

static func _add_bank_slope(group: Node3D, pts: Array[Vector2],
		side_sign: float, mat: Material) -> void:
	# One sloped strip per bank: offset 5.5 at water level ->
	# offset 8.1 at 0.18. Same draw-call count as the old flat
	# bank ribbons.
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var normals := PackedVector3Array()
	var dist := 0.0
	for i in pts.size():
		var dir := Vector2.ZERO
		if i > 0:
			dir += (pts[i] - pts[i - 1]).normalized()
			dist += pts[i].distance_to(pts[i - 1])
		if i < pts.size() - 1:
			dir += (pts[i + 1] - pts[i]).normalized()
		dir = dir.normalized()
		var side := Vector2(-dir.y, dir.x) * side_sign
		var inner: Vector2 = pts[i] + side * 5.5
		var outer: Vector2 = pts[i] + side * 8.1
		verts.append(Vector3(inner.x, WATER_TOP_Y, inner.y))
		verts.append(Vector3(outer.x, 0.18, outer.y))
		uvs.append(Vector2(dist * 0.25, 0.0))
		uvs.append(Vector2(dist * 0.25, 0.65))
		var n := Vector3(-side.x * 0.03, 1.0, -side.y * 0.03).normalized()
		normals.append(n)
		normals.append(n)
	var idx := PackedInt32Array()
	for i in pts.size() - 1:
		var a := i * 2
		if side_sign > 0.0:
			idx.append_array([a, a + 1, a + 2, a + 1, a + 3, a + 2])
		else:
			idx.append_array([a, a + 2, a + 1, a + 1, a + 2, a + 3])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 420.0
	mi.custom_aabb = AABB(Vector3(-790.0, -2.0, -90.0), Vector3(380.0, 10.0, 430.0))
	group.add_child(mi)

static func _add_water_polygon(group: Node3D, poly: PackedVector2Array, y: float) -> void:
	var idx := Geometry2D.triangulate_polygon(poly)
	if idx.is_empty():
		return
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var normals := PackedVector3Array()
	for i in idx:
		var p := poly[i]
		verts.append(Vector3(p.x, y, p.y))
		uvs.append(Vector2(p.x, p.y))
		normals.append(Vector3.UP)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _water_material(0.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 420.0
	mi.custom_aabb = AABB(Vector3(-780.0, -2.0, 150.0), Vector3(380.0, 10.0, 190.0))
	group.add_child(mi)

static func _build_bridges(group: Node3D) -> void:
	# Drivable bridges where district roads cross the river (OSM
	# bridge=yes): deck top flush with the road deck (y=0.19), no
	# step, metal rails and concrete piers like the DK river bridge.
	# No collision on rails/piers, so the deck stays fully passable.
	var asphalt_mat := ExternalAssetLoader.make_road_material("road_yard", "asphalt", Vector2(16.0, 10.0), 0.84)
	var rail_mat := ProceduralTextures.make_material("metal", Color(0.45, 0.47, 0.50), 0.45)
	var pier_mat := ProceduralTextures.make_material("concrete", Color(0.55, 0.55, 0.53), 0.9)
	for b in MiassOldTownData.BRIDGES:
		var a := Vector2(float(b[0]), float(b[1]))
		var c := Vector2(float(b[2]), float(b[3]))
		var width := float(b[4])
		var mid := (a + c) * 0.5
		var length := a.distance_to(c)
		var yaw := -atan2(c.y - a.y, c.x - a.x)
		var deck := _add_box(group, Vector3(mid.x, DECK_TOP_Y - 0.06, mid.y), Vector3(length, 0.12, width), asphalt_mat, false)
		deck.rotation.y = yaw
		var side := Vector2(-(c.y - a.y), c.x - a.x).normalized()
		for s in [-1.0, 1.0]:
			var rp: Vector2 = mid + side * s * (width * 0.5 + RAIL_THICKNESS * 0.5)
			var rail := _add_box(group, Vector3(rp.x, DECK_TOP_Y + 0.43, rp.y), Vector3(length, 0.85, RAIL_THICKNESS), rail_mat, false)
			rail.rotation.y = yaw
		for t in [0.22, 0.5, 0.78]:
			var pp: Vector2 = a.lerp(c, t)
			var pier := _add_box(group, Vector3(pp.x, PIER_TOP_Y - 0.5, pp.y), Vector3(1.6, 1.0, width - 1.0), pier_mat, false)
			pier.rotation.y = yaw

static func _dist_to_segment(p: Vector2, a: Vector2, c: Vector2) -> float:
	var ab := c - a
	var t := 0.0
	if ab.length_squared() > 0.0001:
		t = clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return p.distance_to(a + ab * t)

static func _tree_spot_ok(p: Vector2) -> bool:
	if p.x < -712.0 or p.x > -428.0 or p.y < 14.0 or p.y > 272.0:
		return false
	# Entrance corridor and the "STARY GOROD" sign stay clear.
	if p.x > -738.0 and p.x < -702.0 and p.y < 182.0:
		return false
	if p.distance_to(Vector2(ENTRY_X, 6.0)) < 18.0:
		return false
	for r in MiassOldTownData.ROADS:
		var a := Vector2(float(r[0]), float(r[1]))
		var c := Vector2(float(r[2]), float(r[3]))
		if _dist_to_segment(p, a, c) < float(r[4]) * 0.5 + 2.4:
			return false
	for b in MiassOldTownData.BUILDINGS:
		var bp := Vector2(float(b[0]), float(b[1]))
		if p.distance_to(bp) < maxf(float(b[2]), float(b[3])) * 0.5 + 2.2:
			return false
	var pts: Array = MiassOldTownData.RIVER
	for i in pts.size() - 1:
		var a := Vector2(float(pts[i][0]), float(pts[i][1]))
		var c := Vector2(float(pts[i + 1][0]), float(pts[i + 1][1]))
		if _dist_to_segment(p, a, c) < 9.0:
			return false
	var poly := PackedVector2Array()
	for q in MiassOldTownData.POND:
		poly.append(Vector2(float(q[0]), float(q[1])))
	if Geometry2D.is_point_in_polygon(p, poly):
		return false
	return true

static func _plant_trees(foliage: Node) -> PackedVector2Array:
	# Old-town trees through the shared WindFoliageSystem (wind sway,
	# visibility_range_end 155 like the rest of the world): along
	# streets, in yards and on the river/pond banks, never on roads,
	# houses, the entrance or the sign. Deterministic seed.
	var placed := PackedVector2Array()
	if foliage == null or not foliage.has_method("add_tree"):
		return placed
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261229
	var candidates: Array[Vector2] = []
	for r in MiassOldTownData.ROADS:
		var a := Vector2(float(r[0]), float(r[1]))
		var c := Vector2(float(r[2]), float(r[3]))
		var length := a.distance_to(c)
		if length < 16.0:
			continue
		var dir := (c - a) / length
		var side := Vector2(-dir.y, dir.x)
		var steps := int(length / 15.0)
		for s in steps:
			var base := a + dir * (7.5 + float(s) * 15.0)
			var off := float(r[4]) * 0.5 + rng.randf_range(3.2, 5.5)
			candidates.append(base + side * off)
			candidates.append(base - side * off)
	var pts: Array = MiassOldTownData.RIVER
	for i in pts.size() - 1:
		var a := Vector2(float(pts[i][0]), float(pts[i][1]))
		var c := Vector2(float(pts[i + 1][0]), float(pts[i + 1][1]))
		var length := a.distance_to(c)
		if length < 10.0:
			continue
		var dir := (c - a) / length
		var side := Vector2(-dir.y, dir.x)
		var steps := int(length / 13.0)
		for s in steps:
			var base := a + dir * (6.5 + float(s) * 13.0)
			candidates.append(base + side * rng.randf_range(9.5, 13.0))
			candidates.append(base - side * rng.randf_range(9.5, 13.0))
	for i in 500:
		candidates.append(Vector2(rng.randf_range(-705.0, -435.0), rng.randf_range(18.0, 268.0)))
	# Deterministic shuffle so streets/banks/yards mix evenly.
	for i in range(candidates.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: Vector2 = candidates[i]
		candidates[i] = candidates[j]
		candidates[j] = tmp
	for p in candidates:
		if placed.size() >= 150:
			break
		var too_close := false
		for q in placed:
			if p.distance_squared_to(q) < 64.0:
				too_close = true
				break
		if too_close or not _tree_spot_ok(p):
			continue
		placed.append(p)
		foliage.add_tree(Vector3(p.x, 0.0, p.y), placed.size() % 3)
	return placed

static func _build_roads(group: Node3D) -> Dictionary:
	# Dirt shoulders under the asphalt (wider, lower) + asphalt on top,
	# both single MultiMeshes along the real OSM centrelines.
	# Junction audit (29 Dec): OSM node rounding splits many joints
	# into endpoint pairs 0.2-1.1 m apart and box segments leave
	# corner holes at sharp turns, so every junction cluster gets a
	# flat asphalt disc (top = ROAD_TOP_Y) filling the corner, and
	# near-miss dead ends within 3.6 m of another endpoint (the gaps
	# that isolated 21 segments into 6 fragments) are stitched with a
	# short asphalt link of the narrower width. Real OSM cul-de-sacs
	# and bbox-edge stubs stay open. Bridge ends and the entrance
	# junctions get discs too, so deck/road/connector widths blend
	# with no lateral offset or step.
	var shoulder_xf: Array[Transform3D] = []
	var road_xf: Array[Transform3D] = []
	var endpoints: Array = [] # [pos, seg_index, width]
	for si in MiassOldTownData.ROADS.size():
		var r: Array = MiassOldTownData.ROADS[si]
		var a := Vector2(float(r[0]), float(r[1]))
		var c := Vector2(float(r[2]), float(r[3]))
		var width := float(r[4])
		endpoints.append([a, si, width])
		endpoints.append([c, si, width])
		var mid := (a + c) * 0.5
		var length := a.distance_to(c)
		if length <= 0.8:
			continue
		var yaw := -atan2(c.y - a.y, c.x - a.x)
		shoulder_xf.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(length + width * 0.35, 0.08, width + 1.6)), Vector3(mid.x, 0.08, mid.y)))
		road_xf.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(length + width * 0.35, 0.12, width)), Vector3(mid.x, ROAD_TOP_Y - 0.06, mid.y)))
	# Cluster endpoints within 1.6 m into junction clusters.
	var clusters: Array = [] # {centre, segs:{}, max_width, spread}
	var ep_cluster: Array[int] = []
	for ep in endpoints:
		var pos: Vector2 = ep[0]
		var found := -1
		for ci in clusters.size():
			if pos.distance_to(clusters[ci]["centre"]) <= 1.6:
				found = ci
				break
		if found < 0:
			clusters.append({"centre": pos, "segs": {}, "max_width": 0.0, "spread": 0.0, "count": 0})
			found = clusters.size() - 1
		var cl: Dictionary = clusters[found]
		var n := int(cl["count"])
		cl["centre"] = (cl["centre"] * float(n) + pos) / float(n + 1)
		cl["count"] = n + 1
		cl["segs"][int(ep[1])] = true
		cl["max_width"] = maxf(float(cl["max_width"]), float(ep[2]))
		ep_cluster.append(found)
	for ei in endpoints.size():
		var cl2: Dictionary = clusters[ep_cluster[ei]]
		cl2["spread"] = maxf(float(cl2["spread"]), endpoints[ei][0].distance_to(cl2["centre"]))
	var disc_xf: Array[Transform3D] = []
	var disc_shoulder_xf: Array[Transform3D] = []
	var junction_patches := 0
	for cl in clusters:
		if cl["segs"].size() < 2:
			continue
		var centre: Vector2 = cl["centre"]
		var radius := float(cl["max_width"]) * 0.5 + minf(float(cl["spread"]), 0.6)
		disc_xf.append(Transform3D(Basis.IDENTITY.scaled(Vector3(radius, 0.12, radius)), Vector3(centre.x, ROAD_TOP_Y - 0.06, centre.y)))
		disc_shoulder_xf.append(Transform3D(Basis.IDENTITY.scaled(Vector3(radius + 0.8, 0.08, radius + 0.8)), Vector3(centre.x, 0.08, centre.y)))
		junction_patches += 1
	# Stitch near-miss dead ends (single-segment clusters) to the
	# nearest other endpoint within 3.6 m.
	var gap_links := 0
	var linked_pairs := {}
	for ci in clusters.size():
		var cl3: Dictionary = clusters[ci]
		if cl3["segs"].size() != 1:
			continue
		var centre3: Vector2 = cl3["centre"]
		var best := -1
		var best_d := 3.6
		for cj in clusters.size():
			if cj == ci:
				continue
			var d := centre3.distance_to(clusters[cj]["centre"])
			if d > 0.15 and d <= best_d:
				best_d = d
				best = cj
		if best < 0:
			continue
		var pair_key := "%d_%d" % [mini(ci, best), maxi(ci, best)]
		if linked_pairs.has(pair_key):
			continue
		linked_pairs[pair_key] = true
		var other: Vector2 = clusters[best]["centre"]
		var link_w := minf(float(cl3["max_width"]), float(clusters[best]["max_width"]))
		var lmid := (centre3 + other) * 0.5
		var llen := centre3.distance_to(other)
		var lyaw := -atan2(other.y - centre3.y, other.x - centre3.x)
		shoulder_xf.append(Transform3D(Basis(Vector3.UP, lyaw).scaled(Vector3(llen + link_w * 0.35, 0.08, link_w + 1.6)), Vector3(lmid.x, 0.08, lmid.y)))
		road_xf.append(Transform3D(Basis(Vector3.UP, lyaw).scaled(Vector3(llen + link_w * 0.35, 0.12, link_w)), Vector3(lmid.x, ROAD_TOP_Y - 0.06, lmid.y)))
		disc_xf.append(Transform3D(Basis.IDENTITY.scaled(Vector3(link_w * 0.5, 0.12, link_w * 0.5)), Vector3(lmid.x, ROAD_TOP_Y - 0.06, lmid.y)))
		gap_links += 1
	# Bridge-end and entrance junction discs: deck width 7.0 blends
	# into road width 6.0 / connector width 10.0 with no offset step.
	for b in MiassOldTownData.BRIDGES:
		for bp in [Vector2(float(b[0]), float(b[1])), Vector2(float(b[2]), float(b[3]))]:
			disc_xf.append(Transform3D(Basis.IDENTITY.scaled(Vector3(3.5, 0.12, 3.5)), Vector3(bp.x, ROAD_TOP_Y - 0.06, bp.y)))
			junction_patches += 1
	for jp in [Vector2(ENTRY_X, 168.0), Vector2(-691.0, 168.0)]:
		disc_xf.append(Transform3D(Basis.IDENTITY.scaled(Vector3(4.5, 0.12, 4.5)), Vector3(jp.x, ROAD_TOP_Y - 0.06, jp.y)))
		junction_patches += 1
	# Shoulder strip reads as sidewalk/verge between asphalt and
	# the fitted house setbacks (world triplanar, constant scale).
	var dirt_mat := ProceduralTextures.make_material("sidewalk", Color(0.60, 0.59, 0.56), 0.95)
	dirt_mat.uv1_triplanar = true
	dirt_mat.uv1_world_triplanar = true
	dirt_mat.uv1_scale = Vector3(0.35, 0.35, 0.35)
	_make_mm(shoulder_xf, dirt_mat, group, false)
	var road_mat := StandardMaterial3D.new()
	road_mat.albedo_texture = load("res://textures/road_asphalt.png")
	road_mat.uv1_triplanar = true
	road_mat.uv1_world_triplanar = true
	road_mat.uv1_scale = Vector3(0.25, 0.25, 0.25)
	road_mat.roughness = 0.92
	road_mat.albedo_color = Color(1.3, 1.3, 1.3)
	_make_mm(road_xf, road_mat, group, false)
	_make_disc_mm(disc_shoulder_xf, dirt_mat, group)
	_make_disc_mm(disc_xf, road_mat, group)
	return {"junction_patches": junction_patches, "gap_links": gap_links}

static func _make_disc_mm(xforms: Array, mat: Material, parent: Node3D) -> MultiMeshInstance3D:
	# Flat cylinder discs (unit radius/height, scaled per instance)
	# filling junction corners at exactly road-deck height.
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.0
	cyl.bottom_radius = 1.0
	cyl.height = 1.0
	cyl.radial_segments = 20
	mm.mesh = cyl
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_end = 340.0
	mmi.custom_aabb = AABB(Vector3(-740.0, -2.0, -10.0), Vector3(340.0, 40.0, 330.0))
	parent.add_child(mmi)
	return mmi

static func _build_buildings(group: Node3D, physics: Node) -> void:
	# kind -> [texture or procedural key, triplanar scale]
	var kind_tex := {
		0: ["wood_log", 0.30],
		5: ["wood_log_dark", 0.30],
		1: ["brick_red", 0.30],
		4: ["brick_ochre", 0.30],
		2: ["res://textures/facade_khrush.jpg", 0.08],
		3: ["res://textures/industrial_wall.png", 0.06],
	}
	var buckets := {}
	var roof_buckets := {0: [], 1: [], 2: []}
	var trim_xf: Array = [] # plinth + eave fascia (AO grounding)
	var idx := 0
	var road_overlaps := 0
	var fitted_count := 0
	for b in MiassOldTownData.BUILDINGS:
		# Fitted footprint: setback from the road graph (see
		# fitted_building); no more x1.3 inflation onto asphalt.
		var fit := fitted_building(idx, b)
		var centre: Vector2 = fit["centre"]
		var cx := centre.x; var cz := centre.y
		var w := float(fit["w"]); var dep := float(fit["dep"])
		if float(fit["scale"]) < 0.999 or float(fit["shift"]) > 0.01:
			fitted_count += 1
		if float(fit["residual"]) > 0.40:
			road_overlaps += 1
		var yaw := -deg_to_rad(float(b[4]))
		var floors := int(b[5])
		var kind := int(b[6]) % 10
		var h := float(floors) * 3.0
		var bucket_key := kind
		if kind == 1 and idx % 2 == 1:
			bucket_key = 4 # alternate red/ochre brick
		if kind == 0 and idx % 3 == 2:
			bucket_key = 5 # weathered dark-log izbas among fresh ones
		if not buckets.has(bucket_key):
			buckets[bucket_key] = []
		buckets[bucket_key].append(Transform3D(
			Basis(Vector3.UP, yaw).scaled(Vector3(w, h, dep)),
			Vector3(cx, h * 0.5, cz)))
		var roof_key := idx % 3 if kind <= 1 else 1
		roof_buckets[roof_key].append(Transform3D(
			Basis(Vector3.UP, yaw).scaled(Vector3(w + 0.35, 0.3, dep + 0.35)),
			Vector3(cx, h + 0.15, cz)))
		# Dark plinth at the base + fascia shadow line under the eave:
		# grounds the box and fakes AO where wall meets soil/roof.
		trim_xf.append(Transform3D(
			Basis(Vector3.UP, yaw).scaled(Vector3(w + 0.14, 0.55, dep + 0.14)),
			Vector3(cx, 0.27, cz)))
		trim_xf.append(Transform3D(
			Basis(Vector3.UP, yaw).scaled(Vector3(w + 0.30, 0.22, dep + 0.30)),
			Vector3(cx, h - 0.06, cz)))
		if physics != null and int(b[6]) < 10 and float(fit["residual"]) <= 0.40:
			# AABB of the fitted footprint, shrunk so narrow
			# old-town streets stay passable for BTR/T-72/BMP-2.
			# Residual houses (centre on a centreline) render but
			# never block the road, like kind+10.
			var ca := absf(cos(yaw)); var sa := absf(sin(yaw))
			var hw := (w * ca + dep * sa) * 0.5 * 0.80
			var hd := (w * sa + dep * ca) * 0.5 * 0.80
			physics.register_box(cx, cz, hw, hd, h)
		idx += 1
	for key in buckets:
		var spec: Array = kind_tex[key]
		var mat := StandardMaterial3D.new()
		if String(spec[0]).begins_with("res://"):
			mat.albedo_texture = load(spec[0])
		else:
			mat.albedo_texture = ProceduralTextures.get_texture(spec[0])
		mat.uv1_triplanar = true
		mat.uv1_world_triplanar = true
		var s := float(spec[1])
		mat.uv1_scale = Vector3(s, s, s)
		mat.roughness = 0.88
		_make_mm(buckets[key], mat, group, true)
	var roof_keys := ["roof_rust", "roof_slate", "roof_green"]
	for key in roof_buckets:
		# World triplanar so corrugation pitch is constant in metres
		# instead of stretching over each roof slab's full UV.
		var mat := ProceduralTextures.make_material(roof_keys[key], Color.WHITE, 0.85)
		mat.uv1_triplanar = true
		mat.uv1_world_triplanar = true
		mat.uv1_scale = Vector3(0.42, 0.42, 0.42)
		_make_mm(roof_buckets[key], mat, group, true)
	if not trim_xf.is_empty():
		var trim_mat := StandardMaterial3D.new()
		trim_mat.albedo_color = Color(0.30, 0.28, 0.25)
		trim_mat.roughness = 0.95
		_make_mm(trim_xf, trim_mat, group, false)
	fit_stats = {"fitted": fitted_count, "road_overlaps": road_overlaps}
	group.set_meta("oldtown_road_overlaps", road_overlaps)
	group.set_meta("oldtown_fitted", fitted_count)

static func _make_mm(xforms: Array, mat: Material, parent: Node3D, shadow: bool) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var unit := BoxMesh.new()
	unit.size = Vector3.ONE
	mm.mesh = unit
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_end = 340.0
	mmi.custom_aabb = AABB(Vector3(-740.0, -2.0, -10.0), Vector3(340.0, 40.0, 330.0))
	parent.add_child(mmi)
	return mmi

static func _add_box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material, shadow: bool) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 420.0
	parent.add_child(mi)
	return mi

