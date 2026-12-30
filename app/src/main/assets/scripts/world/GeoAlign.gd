extends RefCounted
class_name GeoAlign

## Single GeoJSON -> Godot alignment source for every district
## layer (old town, GIS east, roads, garages, LEP, terrain belt).
##
## Baked data (MiassOldTownData / MiassGisData) is already in game
## coordinates; this class is the ONE documented converter those
## bakes used, plus the shared ground-height / mask queries and
## the toggleable debug overlay, so no builder invents its own
## magic offset again.
##
## Converter: GeoJSON order is [lon, lat]. East (+lon) -> +X,
## north (+lat) -> -Z, uniform scale 0.22 (game metres per real
## metre) around a district anchor:
##   x = anchor_game.x + (lon - anchor_lon) * cos(anchor_lat)
##       * 111320 * 0.22
##   z = anchor_game.y - (lat - anchor_lat) * 111320 * 0.22

const SCALE := 0.22
const M_PER_DEG_LAT := 111320.0

# District anchors: [anchor_lat, anchor_lon, anchor_game_x, z].
const ANCHOR_OLD_TOWN := [54.9855, 60.1030, -570.0, 140.0]
const ANCHOR_GIS_EAST := [55.049601, 60.109411, 260.0, -38.0]

# Flat playable / GeoJSON rect: military base (x=-1490) through
# the GIS east edge (roads to x=537), GIS north edge (roads to
# z=-538) through the old-town pond (z=322) + private plots.
# The sopki belt rises only OUTSIDE this rect (plus the local
# TV-tower sopka, masked below). Before 30 Dec the belt rect
# ended at x=480 / z=-240, so terrain rose up to 46 m inside
# the GIS district, burying 206 buildings and 417 road segments.
const FLAT_RECT := Rect2(-1490.0, -560.0, 2050.0, 960.0)
const BELT := 300.0
const TOWER_POS := Vector2(60.0, -330.0)
# Tower sopka falloff reaches zero at 85 m: nearest GIS building
# is 92.3 m away, nearest GIS road 93.4 m, so the hill never
# lifts a GeoJSON footprint.
const TOWER_HILL_R := 85.0
const TOWER_HILL_H := 26.0

static var _grid: Dictionary = {}
static var _grid_ready := false
const CELL := 40.0

static func lonlat_to_game(lon: float, lat: float, anchor: Array) -> Vector2:
	var m_per_deg_lon := cos(deg_to_rad(float(anchor[0]))) * M_PER_DEG_LAT
	return Vector2(
		float(anchor[2]) + (lon - float(anchor[1])) * m_per_deg_lon * SCALE,
		float(anchor[3]) - (lat - float(anchor[0])) * M_PER_DEG_LAT * SCALE)

static func sample_ground_height(x: float, z: float) -> float:
	# One height source: flat district ground inside FLAT_RECT
	# (roads/buildings sit on y=0 there), tower sopka locally,
	# Ural belt smoothstep only beyond the rect.
	var p := Vector2(x, z)
	var dx := maxf(maxf(FLAT_RECT.position.x - x,
		x - (FLAT_RECT.position.x + FLAT_RECT.size.x)), 0.0)
	var dz := maxf(maxf(FLAT_RECT.position.y - z,
		z - (FLAT_RECT.position.y + FLAT_RECT.size.y)), 0.0)
	var d := sqrt(dx * dx + dz * dz)
	var h := -0.35
	if d > 0.0:
		var t := clampf(d / BELT, 0.0, 1.0)
		var rise := t * t * (3.0 - 2.0 * t)
		var ridge := 0.62 + 0.38 * sin(x * 0.011 + z * 0.017) \
			* sin(x * 0.004 - z * 0.009 + 1.7)
		h += rise * 58.0 * ridge
	var td := p.distance_to(TOWER_POS)
	if td < TOWER_HILL_R:
		var fall := 1.0 - td / TOWER_HILL_R
		h += TOWER_HILL_H * fall * fall * (3.0 - 2.0 * fall)
	return h

# --- Spatial mask over baked GeoJSON footprints / centrelines ---

static func _cell_key(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / CELL), floori(p.y / CELL))

static func _grid_add(kind: String, item: Array, aabb: Rect2) -> void:
	var c0 := _cell_key(aabb.position)
	var c1 := _cell_key(aabb.position + aabb.size)
	for cx in range(c0.x, c1.x + 1):
		for cz in range(c0.y, c1.y + 1):
			var key := Vector3i(cx, cz, 0)
			if not _grid.has(key):
				_grid[key] = []
			(_grid[key] as Array).append([kind, item])

static func _ensure_grid() -> void:
	if _grid_ready:
		return
	_grid_ready = true
	for b in MiassOldTownData.BUILDINGS:
		var c := Vector2(float(b[0]), float(b[1]))
		var r := Vector2(float(b[2]), float(b[3])).length() * 0.5 + 3.0
		_grid_add("building", b, Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0))
	for b in MiassGisData.BUILDINGS:
		var c := Vector2(float(b[0]), float(b[1]))
		var half := Vector2(float(b[2]), float(b[3])) * 0.5 + Vector2(3, 3)
		_grid_add("building", [b[0], b[1], b[2], b[3], 0.0],
			Rect2(c - half, half * 2.0))
	for r in MiassOldTownData.ROADS:
		var a := Vector2(float(r[0]), float(r[1]))
		var c := Vector2(float(r[2]), float(r[3]))
		var pad := float(r[4]) * 0.5 + 3.0
		_grid_add("road", r, Rect2(
			Vector2(minf(a.x, c.x), minf(a.y, c.y)) - Vector2(pad, pad),
			Vector2(absf(c.x - a.x), absf(c.y - a.y)) + Vector2(pad, pad) * 2.0))
	for r in MiassGisData.ROADS:
		var a := Vector2(float(r[0]), float(r[1]))
		var c := Vector2(float(r[2]), float(r[3]))
		var pad := 6.5
		_grid_add("road", [r[0], r[1], r[2], r[3], 7.0], Rect2(
			Vector2(minf(a.x, c.x), minf(a.y, c.y)) - Vector2(pad, pad),
			Vector2(absf(c.x - a.x), absf(c.y - a.y)) + Vector2(pad, pad) * 2.0))

static func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
	return p.distance_to(a + ab * t)

static func mask_blocked(p: Vector2, clearance: float = 2.0) -> bool:
	# True inside a GeoJSON building footprint / road corridor,
	# on the LEP line, or on the TV-tower pad: forest, kurumnik
	# scatter and decor must be cut out here.
	if p.distance_to(TOWER_POS) < 16.0:
		return true
	if p.y > -20.0 and p.y < -12.0 and p.x > -1340.0 and p.x < 180.0:
		return true # highway LEP line z=-16
	_ensure_grid()
	var key := Vector3i(_cell_key(p).x, _cell_key(p).y, 0)
	if not _grid.has(key):
		return false
	for entry in _grid[key]:
		var item: Array = entry[1]
		if entry[0] == "building":
			var c := Vector2(float(item[0]), float(item[1]))
			var yaw := -deg_to_rad(float(item[4])) if item.size() > 4 else 0.0
			var local := (p - c).rotated(-yaw)
			if absf(local.x) <= float(item[2]) * 0.5 + clearance \
					and absf(local.y) <= float(item[3]) * 0.5 + clearance:
				return true
		else:
			var a := Vector2(float(item[0]), float(item[1]))
			var b := Vector2(float(item[2]), float(item[3]))
			if _seg_dist(p, a, b) <= float(item[4]) * 0.5 + clearance:
				return true
	return false

static func audit_alignment() -> Dictionary:
	# Numeric proof for tests/report: terrain height under every
	# GeoJSON building centre and road midpoint must stay flat.
	var buried_b := 0
	var buried_r := 0
	var max_h := -99.0
	for b in MiassOldTownData.BUILDINGS:
		var h := sample_ground_height(float(b[0]), float(b[1]))
		max_h = maxf(max_h, h)
		if h > 0.5:
			buried_b += 1
	for b in MiassGisData.BUILDINGS:
		var h := sample_ground_height(float(b[0]), float(b[1]))
		max_h = maxf(max_h, h)
		if h > 0.5:
			buried_b += 1
	for r in MiassOldTownData.ROADS:
		if sample_ground_height((float(r[0]) + float(r[2])) * 0.5,
				(float(r[1]) + float(r[3])) * 0.5) > 0.5:
			buried_r += 1
	for r in MiassGisData.ROADS:
		if sample_ground_height((float(r[0]) + float(r[2])) * 0.5,
				(float(r[1]) + float(r[3])) * 0.5) > 0.5:
			buried_r += 1
	return {"buried_buildings": buried_b, "buried_roads": buried_r,
		"max_height_under_buildings": max_h}

# --- Toggleable debug overlay (off by default, 1 draw call) ---

static func build_debug_overlay(parent: Node3D) -> MeshInstance3D:
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var y := 0.6
	var add_line := func(a: Vector2, b: Vector2, c: Color) -> void:
		verts.append(Vector3(a.x, y, a.y))
		verts.append(Vector3(b.x, y, b.y))
		cols.append(c)
		cols.append(c)
	# Building footprint outlines (old town yawed, GIS axis-aligned).
	for b in MiassOldTownData.BUILDINGS:
		var c := Vector2(float(b[0]), float(b[1]))
		var yaw := -deg_to_rad(float(b[4]))
		var hw := float(b[2]) * 0.5
		var hd := float(b[3]) * 0.5
		var corners: Array[Vector2] = []
		for s in [Vector2(-hw, -hd), Vector2(hw, -hd),
				Vector2(hw, hd), Vector2(-hw, hd)]:
			corners.append(c + s.rotated(yaw))
		for i in 4:
			add_line.call(corners[i], corners[(i + 1) % 4], Color(1, 0.25, 0.2))
	for b in MiassGisData.BUILDINGS:
		var c := Vector2(float(b[0]), float(b[1]))
		var hw := float(b[2]) * 0.5
		var hd := float(b[3]) * 0.5
		var corners := [c + Vector2(-hw, -hd), c + Vector2(hw, -hd),
			c + Vector2(hw, hd), c + Vector2(-hw, hd)]
		for i in 4:
			add_line.call(corners[i], corners[(i + 1) % 4], Color(1, 0.25, 0.2))
	# Road centrelines.
	for r in MiassOldTownData.ROADS:
		add_line.call(Vector2(float(r[0]), float(r[1])),
			Vector2(float(r[2]), float(r[3])), Color(0.2, 0.9, 1))
	for r in MiassGisData.ROADS:
		add_line.call(Vector2(float(r[0]), float(r[1])),
			Vector2(float(r[2]), float(r[3])), Color(0.2, 0.9, 1))
	# Flat-rect bbox + height probe crosses.
	var fr := FLAT_RECT
	var bc := [fr.position, fr.position + Vector2(fr.size.x, 0),
		fr.position + fr.size, fr.position + Vector2(0, fr.size.y)]
	for i in 4:
		add_line.call(bc[i], bc[(i + 1) % 4], Color(1, 0.9, 0.2))
	for probe in [Vector2(-570, 140), Vector2(260, -38), TOWER_POS,
			Vector2(430, -430), Vector2(-640, 90)]:
		add_line.call(probe + Vector2(-6, 0), probe + Vector2(6, 0),
			Color(0.3, 1, 0.3))
		add_line.call(probe + Vector2(0, -6), probe + Vector2(0, 6),
			Color(0.3, 1, 0.3))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = cols
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, arrays)
	var mi := MeshInstance3D.new()
	mi.name = "GeoDebugOverlay"
	mi.mesh = mesh
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.no_depth_test = true
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-1800, -2, -900), Vector3(2600, 140, 1600))
	mi.visible = false
	parent.add_child(mi)
	return mi
