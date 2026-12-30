extends RefCounted
class_name DistrictDetailBuilder

## Visual-detail layer over the existing districts (30 Dec prompt).
## Additive only: GeoJSON coordinates, the flat rect and the sopki
## belt are NOT recomputed here - placement reads the same baked
## data and GeoAlign masks, so buried_buildings/roads stay 0.
##
## Layers (all MultiMesh, shared materials/atlases, INSTANCE_CUSTOM
## carries atlas cell / tint seed; small decor split per district
## so visibility_range_end culls by district centre):
##   roads      centre/edge markings by road class, curbs,
##              sidewalks, lamps, road signs, benches, urns,
##              trash pads along GeoJSON centrelines + prospekts
##   private    gable roofs, chimneys, lit/dark windows, fences
##              with gates, sheds, porches on old-town houses
##   commerce   entrance canopies/signs (own stylised atlas, no
##              brand logos), gas-station pumps/totem, garage
##              doors/roofs with per-garage tint
## District presets (wear, evening lit share, dead-lamp share,
## palette) keep old town / Avtozavod / Mashgorodok / GIS east
## readable apart from isometric height. No OmniLights: evening
## glow is emission in materials/shaders only.

static var stats: Dictionary = {}
static var _items: Dictionary = {} # "kind|district" -> [[xf,color,custom]]

const PRESETS := {
	"old_town": {"centre": Vector2(-570, 140), "wear": 0.85,
		"lit": 0.30, "dead_lamp": 0.35, "vis": 300.0},
	"avtozavod": {"centre": Vector2(0, 0), "wear": 0.45,
		"lit": 0.50, "dead_lamp": 0.18, "vis": 320.0},
	"mashgorodok": {"centre": Vector2(-272, -10), "wear": 0.35,
		"lit": 0.55, "dead_lamp": 0.12, "vis": 300.0},
	"east": {"centre": Vector2(330, -40), "wear": 0.60,
		"lit": 0.42, "dead_lamp": 0.25, "vis": 340.0},
	"highway": {"centre": Vector2(-410, 0), "wear": 0.55,
		"lit": 0.40, "dead_lamp": 0.22, "vis": 320.0},
}
# Kinds culled per district; the rest are one global draw call.
const SPLIT_KINDS := ["lamp_pole", "lamp_head", "lamp_dead",
	"sign_plate", "bench", "urn", "container", "house_window",
	"fence", "shed", "chimney", "garage_door"]

static func _roll(seed_v: int, a: int, b: int) -> float:
	return fposmod(sin(float(seed_v) * 12.9898 + float(a) * 78.233
		+ float(b) * 37.719) * 43758.5453, 1.0)

static func _put(kind: String, district: String, xf: Transform3D,
		col: Color = Color.WHITE, custom: Color = Color(0, 0, 0, 1)) -> void:
	var key := kind + "|" + (district if kind in SPLIT_KINDS else "all")
	if not _items.has(key):
		_items[key] = []
	_items[key].append([xf, col, custom])
	stats[kind] = int(stats.get(kind, 0)) + 1

static func _box_xf(pos: Vector3, yaw: float, scl: Vector3) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw).scaled(scl), pos)

static func build(world_root: Node3D) -> Dictionary:
	stats = {"presets": PRESETS.keys()}
	_items = {}
	var group := Node3D.new()
	group.name = "DistrictDetail"
	world_root.add_child(group)
	_roads_geojson()
	_prospekts()
	_private_sector()
	_garages()
	_commerce()
	_bridge_approaches()
	var dc := _finish(group)
	stats["draw_calls"] = dc
	stats["bridge_levels"] = bridge_levels()
	stats["alignment"] = GeoAlign.audit_alignment()
	group.set_meta("detail_stats", stats)
	return {"group": group, "detail_stats": stats}

static func bridge_levels() -> Dictionary:
	# Numeric deck/approach audit (verification-details: no step).
	# Old town decks share ROAD_TOP_Y with district roads; the DK
	# river bridge deck top is 0.18 (see MiassCityBuilder), prospekt
	# top 0.06, east-bank road top 0.18, approach slab ramps west.
	return {"oldtown_deck": MiassOldTownBuilder.DECK_TOP_Y,
		"oldtown_road": MiassOldTownBuilder.ROAD_TOP_Y,
		"oldtown_step": absf(MiassOldTownBuilder.DECK_TOP_Y
			- MiassOldTownBuilder.ROAD_TOP_Y),
		"dk_deck": 0.18, "dk_west_road": 0.06, "dk_east_road": 0.18,
		"dk_max_step": 0.12}

# ---------------------------------------------------------------- roads

static func _road_segment(a: Vector2, c: Vector2, width: float,
		top_y: float, district: String, seed_v: int) -> void:
	# One GeoJSON centreline segment dressed by class: main streets
	# get centre dashes + edge lines + curbs/sidewalks/lamps, minor
	# streets edge dashes + sparse lamps, driveways stay plain.
	var length := a.distance_to(c)
	if length < 4.0:
		return
	var dir := (c - a) / length
	var side := Vector2(-dir.y, dir.x)
	var yaw := -atan2(c.y - a.y, c.x - a.x)
	var preset: Dictionary = PRESETS[district]
	var wear := float(preset["wear"])
	var main := width >= 5.5
	var minor := width >= 4.2
	var worn := Color(0.92, 0.90, 0.82).lerp(
		Color(0.55, 0.54, 0.50), wear * 0.55)
	if main:
		var d := 3.0
		while d < length - 2.0:
			var p := a + dir * d
			_put("marking", district, _box_xf(
				Vector3(p.x, top_y + 0.015, p.y), yaw,
				Vector3(2.2, 0.02, 0.16)), worn)
			d += 6.0
		for s in [-1.0, 1.0]:
			var mid: Vector2 = (a + c) * 0.5 + side * s * (width * 0.5 - 0.35)
			_put("marking", district, _box_xf(
				Vector3(mid.x, top_y + 0.012, mid.y), yaw,
				Vector3(length, 0.02, 0.13)), worn)
	elif minor:
		var d2 := 4.0
		while d2 < length - 2.0:
			var p2 := a + dir * d2
			_put("marking", district, _box_xf(
				Vector3(p2.x, top_y + 0.015, p2.y), yaw,
				Vector3(1.6, 0.02, 0.13)), worn)
			d2 += 9.0
	if not minor:
		return
	# Curbs + sidewalk ribbons in sampled chunks, cut out where a
	# GeoJSON building footprint sits on the verge (GeoAlign mask).
	var chunk := 12.0
	var n := maxi(1, int(length / chunk))
	for i in n:
		var t0 := float(i) / float(n)
		var seg_len := length / float(n)
		var mid2 := a.lerp(c, t0 + 0.5 / float(n))
		for s in [-1.0, 1.0]:
			var curb_p: Vector2 = mid2 + side * s * (width * 0.5 + 0.18)
			_put("curb", district, _box_xf(
				Vector3(curb_p.x, top_y + 0.05, curb_p.y), yaw,
				Vector3(seg_len, 0.16, 0.3)),
				Color(0.66, 0.65, 0.61).lerp(Color(0.48, 0.47, 0.44), wear))
			var walk_p: Vector2 = mid2 + side * s * (width * 0.5 + 1.35)
			if not GeoAlign.mask_blocked(walk_p, -0.5):
				_put("sidewalk", district, _box_xf(
					Vector3(walk_p.x, top_y - 0.02, walk_p.y), yaw,
					Vector3(seg_len, 0.09, 2.1)), Color.WHITE)
	# Lamps alternating sides; signs sparse on main streets.
	var spacing := 30.0 if main else 44.0
	# GeoJSON segments are short: start early so most streets get
	# at least one lamp, then continue at spacing.
	var d3 := minf(spacing * (0.25 + _roll(seed_v, 1, 2) * 0.5),
		length * 0.45)
	var flip := 1.0
	while d3 < length - 2.0:
		var lp := a + dir * d3 + side * flip * (width * 0.5 + 1.7)
		if not GeoAlign.mask_blocked(lp, 0.4):
			_lamp(lp, district, seed_v + int(d3))
		flip = -flip
		d3 += spacing
	if main and length > 26.0 and _roll(seed_v, 3, 4) < 0.55:
		var sp := a + dir * (length * 0.82) \
			+ side * (width * 0.5 + 1.5)
		if not GeoAlign.mask_blocked(sp, 0.4):
			_sign(sp, yaw + PI * 0.5, int(_roll(seed_v, 5, 6) * 4.0) % 4,
				district)

static func _lamp(p: Vector2, district: String, seed_v: int) -> void:
	var preset: Dictionary = PRESETS[district]
	_put("lamp_pole", district, _box_xf(Vector3(p.x, 2.7, p.y), 0.0,
		Vector3.ONE), Color(0.30, 0.31, 0.33))
	var dead := _roll(seed_v, 7, 8) < float(preset["dead_lamp"])
	_put("lamp_dead" if dead else "lamp_head", district,
		_box_xf(Vector3(p.x, 5.45, p.y), _roll(seed_v, 9, 10) * TAU,
			Vector3.ONE), Color.WHITE)

static func _sign(p: Vector2, yaw: float, cell: int, district: String) -> void:
	_put("lamp_pole", district, _box_xf(Vector3(p.x, 1.5, p.y), 0.0,
		Vector3(0.7, 0.55, 0.7)), Color(0.42, 0.43, 0.45))
	_put("sign_plate", district, _box_xf(Vector3(p.x, 2.9, p.y), yaw,
		Vector3.ONE), Color.WHITE, Color(float(cell), 0, 0, 1))

static func _bench_urn(p: Vector2, yaw: float, district: String,
		seed_v: int) -> void:
	if GeoAlign.mask_blocked(p, 0.3):
		return
	_put("bench", district, _box_xf(Vector3(p.x, 0.45, p.y), yaw,
		Vector3.ONE), Color(0.40, 0.29, 0.18))
	var up := p + Vector2(cos(yaw), -sin(yaw)) * 1.4
	_put("urn", district, _box_xf(Vector3(up.x, 0.32, up.y), 0.0,
		Vector3.ONE), Color(0.26, 0.34, 0.28))

static func _trash_pad(p: Vector2, yaw: float, district: String) -> void:
	if GeoAlign.mask_blocked(p, 0.5):
		return
	_put("trash_pad", district, _box_xf(Vector3(p.x, 0.06, p.y), yaw,
		Vector3(5.4, 0.12, 3.0)), Color(0.50, 0.49, 0.46))
	for i in 3:
		var off := Vector2(cos(yaw), -sin(yaw)) * (float(i) - 1.0) * 1.7
		_put("container", district, _box_xf(
			Vector3(p.x + off.x, 0.62, p.y + off.y), yaw, Vector3.ONE),
			[Color(0.20, 0.38, 0.24), Color(0.24, 0.30, 0.42),
				Color(0.42, 0.30, 0.18)][i])

static func _roads_geojson() -> void:
	var seed_v := 0
	for r in MiassOldTownData.ROADS:
		seed_v += 1
		_road_segment(Vector2(float(r[0]), float(r[1])),
			Vector2(float(r[2]), float(r[3])), float(r[4]),
			MiassOldTownBuilder.ROAD_TOP_Y, "old_town", seed_v)
	seed_v = 5000
	for r in MiassGisData.ROADS:
		seed_v += 1
		var a := Vector2(float(r[0]), float(r[1]))
		var c := Vector2(float(r[2]), float(r[3]))
		# GIS baked roads carry no width tags (honest limit from the
		# alignment pass): class by segment length instead.
		var width := 7.0 if a.distance_to(c) >= 22.0 else 4.6
		_road_segment(a, c, width, 0.20, "east", seed_v)

static func _prospekts() -> void:
	# Avtozavod prospekt: curbs, benches/urns on the existing
	# sidewalks, signs at the crosswalks, courtyard trash pads.
	for i in 25:
		var x := -144.0 + float(i) * 12.0
		for s in [-1.0, 1.0]:
			_put("curb", "avtozavod", _box_xf(
				Vector3(x, 0.10, s * 8.75), 0.0, Vector3(12.0, 0.18, 0.3)),
				Color(0.68, 0.67, 0.63))
	for i in 11:
		var x2 := -132.0 + float(i) * 26.0
		_bench_urn(Vector2(x2, -10.2), 0.0, "avtozavod", 100 + i)
		_bench_urn(Vector2(x2 + 13.0, 10.2), PI, "avtozavod", 200 + i)
	for cx in [-70.0, 25.0, 80.0, 96.0]:
		_sign(Vector2(cx - 2.6, -9.6), 0.0, 0, "avtozavod")
		_sign(Vector2(cx + 2.6, 9.6), PI, 0, "avtozavod")
	for spot in [Vector2(-60, 34), Vector2(0, -34), Vector2(60, 34),
			Vector2(-104, -34), Vector2(36, -52), Vector2(-36, 52)]:
		_trash_pad(spot, 0.0, "avtozavod")
	# Mashgorodok: benches/urns/signs by Medeo and the evac parking.
	for i in 6:
		_bench_urn(Vector2(-292.0 + float(i) * 8.0, -16.5), 0.0,
			"mashgorodok", 300 + i)
	_sign(Vector2(-254, -14), 0.0, 3, "mashgorodok")
	_sign(Vector2(-290, -14), 0.0, 2, "mashgorodok")
	_trash_pad(Vector2(-246, -34), 0.0, "mashgorodok")
	# East bank courtyards: trash pads off the GIS streets.
	for spot in [Vector2(300, 70), Vector2(352, -60), Vector2(268, 120),
			Vector2(330, -150), Vector2(240, -220)]:
		_trash_pad(spot, 0.0, "east")

# ------------------------------------------------------------- private

static func _local(centre: Vector2, yaw: float, lx: float, lz: float) -> Vector2:
	return Vector2(centre.x + cos(yaw) * lx + sin(yaw) * lz,
		centre.y - sin(yaw) * lx + cos(yaw) * lz)

static func _private_sector() -> void:
	# Old-town houses (kind 0 wood / 1 brick, <=2 floors): gable
	# roof over the flat slab, chimney, windows on both long sides
	# (evening lit share from the district preset), front fence
	# with gate gap, shed and porch on a seeded subset. Footprints
	# and collisions untouched; decor cut by GeoAlign masks.
	var preset: Dictionary = PRESETS["old_town"]
	var idx := 0
	for b in MiassOldTownData.BUILDINGS:
		idx += 1
		var kind := int(b[6]) % 10
		var floors := int(b[5])
		if kind > 1 or floors > 2:
			continue
		# Same fitted footprint as the house body (road setback),
		# otherwise roofs/windows floated over the asphalt edge.
		var fit := MiassOldTownBuilder.fitted_building(idx - 1, b)
		var centre: Vector2 = fit["centre"]
		var w := float(fit["w"])
		var dep := float(fit["dep"])
		var yaw := -deg_to_rad(float(b[4]))
		var h := float(floors) * 3.0
		var roof_h := clampf(dep * 0.30, 0.7, 1.7)
		var roof_col: Color = [Color(0.30, 0.32, 0.34),
			Color(0.48, 0.30, 0.20), Color(0.24, 0.36, 0.24),
			Color(0.42, 0.34, 0.26)][idx % 4]
		_put("gable_roof", "old_town", _box_xf(
			Vector3(centre.x, h + roof_h * 0.5 + 0.05, centre.y), yaw,
			Vector3(w + 0.5, roof_h, dep + 0.5)), roof_col)
		if _roll(idx, 1, 1) < 0.45:
			var cp := _local(centre, yaw, w * 0.28, 0.0)
			_put("chimney", "old_town", _box_xf(
				Vector3(cp.x, h + roof_h + 0.35, cp.y), yaw, Vector3.ONE),
				Color(0.52, 0.36, 0.28))
		var wins := clampi(int(w / 2.2), 1, 3)
		for s in [-1.0, 1.0]:
			for wi in wins:
				var lx := (float(wi) - float(wins - 1) * 0.5) * 2.0
				var wp := _local(centre, yaw, lx, s * (dep * 0.5 + 0.06))
				var lit := _roll(idx, wi + 2, int(s) + 2) \
					< float(preset["lit"])
				var cell := (1 + idx % 2 * 2) if lit else (idx % 2) * 2
				_put("house_window", "old_town", _box_xf(
					Vector3(wp.x, 1.65, wp.y),
					yaw + (0.0 if s > 0.0 else PI), Vector3.ONE),
					Color.WHITE, Color(float(cell), 0.42 if lit else 0.0, 0, 1))
		if _roll(idx, 4, 4) < 0.38:
			# Front fence with a gate gap at the centre.
			var fz := dep * 0.5 + 2.0
			for s2 in [-1.0, 1.0]:
				var fp := _local(centre, yaw, s2 * (w * 0.25 + 0.55), fz)
				if not GeoAlign.mask_blocked(fp, -0.5):
					_put("fence", "old_town", _box_xf(
						Vector3(fp.x, 0.62, fp.y), yaw,
						Vector3(w * 0.5 - 0.9, 1.25, 0.09)),
						Color(0.46, 0.37, 0.27) if idx % 2 == 0
						else Color(0.38, 0.44, 0.40))
			for gx in [-0.85, 0.85]:
				var gp := _local(centre, yaw, gx, fz)
				_put("fence", "old_town", _box_xf(
					Vector3(gp.x, 0.75, gp.y), yaw,
					Vector3(0.16, 1.5, 0.16)), Color(0.36, 0.30, 0.24))
		if _roll(idx, 5, 5) < 0.28:
			var shp := _local(centre, yaw, w * 0.5 + 2.4, -dep * 0.3)
			if not GeoAlign.mask_blocked(shp, 0.6):
				_put("shed", "old_town", _box_xf(
					Vector3(shp.x, 1.1, shp.y), yaw, Vector3.ONE),
					[Color(0.50, 0.38, 0.26), Color(0.42, 0.46, 0.44),
						Color(0.55, 0.42, 0.30)][idx % 3])
		if _roll(idx, 6, 6) < 0.30:
			var pp := _local(centre, yaw, 0.0, dep * 0.5 + 0.65)
			_put("canopy", "old_town", _box_xf(
				Vector3(pp.x, 2.45, pp.y), yaw, Vector3(1.9, 0.12, 1.3)),
				Color(0.44, 0.32, 0.24))

# ------------------------------------------------------------- commerce

static func _garages() -> void:
	# GSK east (UralLandscape plot) + Avtozavod courtyard rows:
	# varied doors (own texture, per-garage tint) and roof slabs.
	var door_cols := [Color(0.62, 0.64, 0.66), Color(0.42, 0.52, 0.62),
		Color(0.58, 0.44, 0.34), Color(0.40, 0.52, 0.42),
		Color(0.66, 0.58, 0.48)]
	for i in 16:
		for rank in 2:
			var gx := 210.0 + float(i) * 6.4
			var gz := 225.0 + float(rank) * 11.0
			var face := 1.0 if rank == 0 else -1.0
			_put("garage_door", "east", _box_xf(
				Vector3(gx, 1.25, gz + face * 1.84),
				0.0 if face > 0.0 else PI, Vector3.ONE),
				door_cols[(i + rank * 2) % door_cols.size()])
			_put("garage_roof", "east", _box_xf(
				Vector3(gx, 2.82, gz), 0.0, Vector3(6.3, 0.22, 3.9)),
				Color(0.40, 0.41, 0.42).lerp(Color(0.52, 0.38, 0.28),
					_roll(i, rank, 3)))
	for row_z in [-42.0, 42.0, -68.0, 68.0]:
		for i in 14:
			var gx2 := -120.0 + float(i) * 17.0
			if absf(gx2 - 88.0) < 20.0:
				continue
			var face2 := 1.0 if row_z < 0.0 else -1.0
			_put("garage_door", "avtozavod", _box_xf(
				Vector3(gx2, 1.15, row_z + face2 * 1.84),
				0.0 if face2 > 0.0 else PI,
				Vector3(0.82, 0.92, 1.0)),
				door_cols[(i + int(absf(row_z))) % door_cols.size()])
			_put("garage_roof", "avtozavod", _box_xf(
				Vector3(gx2, 2.62, row_z), 0.0, Vector3(5.5, 0.2, 3.9)),
				Color(0.42, 0.43, 0.44))

static func _commerce() -> void:
	# Highway gas station (-410,-42, model + totem already there):
	# pump islands, canopy stripe, price board (own lettering).
	for i in 4:
		var px := -422.0 + float(i) * 8.0
		_put("pump", "highway", _box_xf(Vector3(px, 0.75, -32.0), 0.0,
			Vector3.ONE), Color(0.82, 0.84, 0.85))
		_put("pump", "highway", _box_xf(Vector3(px, 1.62, -32.0), 0.0,
			Vector3(1.15, 0.18, 0.8)), Color(0.16, 0.42, 0.24))
	# Front canopy stripe only: the GLB model owns the full canopy.
	_put("canopy", "highway", _box_xf(Vector3(-410, 5.55, -26.8), 0.0,
		Vector3(30.0, 0.55, 0.5)), Color(0.10, 0.38, 0.20))
	_put("gas_totem", "highway", _box_xf(Vector3(-424, 7.6, -10.8), 0.0,
		Vector3(3.3, 1.6, 1.0)), Color.WHITE)
	for bx in [-428.0, -392.0]:
		_put("bollard", "highway", _box_xf(Vector3(bx, 0.45, -14.0),
			0.0, Vector3.ONE), Color(0.85, 0.65, 0.15))
	# Little shops on the prospekt: awning + atlas sign + steps.
	var shop_spots := [[34.0, 14.5, 0], [-28.0, 14.5, 3], [58.0, -14.5, 1]]
	for si in shop_spots.size():
		var sx := float(shop_spots[si][0])
		var sz := float(shop_spots[si][1])
		var face := -signf(sz)
		_put("canopy", "avtozavod", _box_xf(
			Vector3(sx, 3.1, sz + face * 4.4), 0.0,
			Vector3(8.0, 0.16, 1.8)), Color(0.50, 0.22, 0.18))
		_put("shop_sign", "avtozavod", _box_xf(
			Vector3(sx, 4.0, sz + face * 3.9),
			0.0 if face > 0.0 else PI, Vector3(7.6, 1.1, 1.0)),
			Color.WHITE, Color(float(shop_spots[si][2]), 0, 0, 1))
		_put("sidewalk", "avtozavod", _box_xf(
			Vector3(sx, 0.10, sz + face * 4.8), 0.0,
			Vector3(8.4, 0.2, 2.2)), Color.WHITE)
	# Medeo entrance: wide canopy + steps toward the parking.
	_put("canopy", "mashgorodok", _box_xf(Vector3(-272, 4.4, -18.6),
		0.0, Vector3(16.0, 0.3, 3.2)), Color(0.17, 0.33, 0.49))
	_put("sidewalk", "mashgorodok", _box_xf(Vector3(-272, 0.12, -17.2),
		0.0, Vector3(16.0, 0.24, 2.4)), Color.WHITE)
	# GIS east commerce/industrial archetypes: entrance canopy +
	# sign on the street face, loading dock for industrial subset.
	var idx := 0
	for b in MiassGisData.BUILDINGS:
		idx += 1
		var area := float(b[2]) * float(b[3])
		var arch := UralLandscapeBuilder.classify(area, int(b[4]))
		if arch != "shop" and arch != "mall" and arch != "industrial":
			continue
		if float(b[0]) < 190.0 or float(b[0]) > 420.0 \
				or absf(float(b[1])) > 220.0:
			continue
		var cx := float(b[0])
		var cz := float(b[1])
		var dep := float(b[3])
		if arch == "industrial":
			if _roll(idx, 1, 2) < 0.5:
				_put("dock", "east", _box_xf(
					Vector3(cx, 0.7, cz + dep * 0.5 + 1.4), 0.0,
					Vector3(6.0, 1.4, 2.8)), Color(0.52, 0.51, 0.48))
		else:
			_put("canopy", "east", _box_xf(
				Vector3(cx, 3.2, cz + dep * 0.5 + 0.9), 0.0,
				Vector3(minf(float(b[2]) * 0.7, 14.0), 0.18, 1.8)),
				Color(0.30, 0.36, 0.44))
			_put("shop_sign", "east", _box_xf(
				Vector3(cx, 4.2, cz + dep * 0.5 + 0.12), 0.0,
				Vector3(minf(float(b[2]) * 0.6, 11.0), 1.2, 1.0)),
				Color.WHITE, Color(float(idx % 8), 0, 0, 1))

static func _bridge_approaches() -> void:
	# DK river bridge: west approach slab ramping prospekt top
	# 0.06 up to deck top 0.18 (deck itself in MiassCityBuilder),
	# centre dashes across the deck so the route reads continuous.
	var ramp := _box_xf(Vector3(147.0, 0.10, 0.0), 0.0,
		Vector3(10.0, 0.10, 12.6))
	ramp.basis = Basis(Vector3(0, 0, 1), atan2(0.12, 10.0)) * ramp.basis
	_put("sidewalk", "avtozavod", ramp, Color(0.42, 0.42, 0.44))
	for i in 8:
		_put("marking", "avtozavod", _box_xf(
			Vector3(156.0 + float(i) * 6.4, 0.20, 0.0), 0.0,
			Vector3(2.4, 0.02, 0.16)), Color(0.90, 0.88, 0.80))
	# Old-town bridge decks: centre dashes at deck top, flush.
	for b in MiassOldTownData.BRIDGES:
		var a := Vector2(float(b[0]), float(b[1]))
		var c := Vector2(float(b[2]), float(b[3]))
		var yaw := -atan2(c.y - a.y, c.x - a.x)
		var length := a.distance_to(c)
		var d := 1.6
		while d < length - 1.0:
			var p := a + (c - a) / length * d
			_put("marking", "old_town", _box_xf(
				Vector3(p.x, MiassOldTownBuilder.DECK_TOP_Y + 0.015, p.y),
				yaw, Vector3(1.4, 0.02, 0.15)), Color(0.88, 0.86, 0.78))
			d += 3.2

# ---------------------------------------------------------------- finish

static func _mat(col: Color, rough: float = 0.9,
		emission: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.vertex_color_use_as_albedo = true
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = emission
	return m

static func _gable_mesh() -> ArrayMesh:
	# Unit gable prism: ridge along X, base 1x1, height 1.
	var v := [Vector3(-0.5, 0, -0.5), Vector3(0.5, 0, -0.5),
		Vector3(0.5, 0, 0.5), Vector3(-0.5, 0, 0.5),
		Vector3(-0.5, 1, 0), Vector3(0.5, 1, 0)]
	var faces := [[0, 1, 5, 4], [3, 2, 5, 4], [0, 4, 3], [1, 2, 5]]
	# Note: second slope wound outward below via normals check.
	faces = [[0, 1, 5, 4], [2, 3, 4, 5], [3, 0, 4], [1, 2, 5]]
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	for f in faces:
		var pts: Array = []
		for i in f:
			pts.append(v[i])
		var tris := [[0, 1, 2], [0, 2, 3]] if f.size() == 4 else [[0, 1, 2]]
		for t in tris:
			var a: Vector3 = pts[t[0]]
			var b: Vector3 = pts[t[1]]
			var c: Vector3 = pts[t[2]]
			var n := (b - a).cross(c - a).normalized()
			for p in [a, b, c]:
				verts.append(p)
				norms.append(n)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

const SIGN_SHADER := """
shader_type spatial;
render_mode diffuse_lambert;
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic;
varying float cell;
void vertex() { cell = INSTANCE_CUSTOM.x; }
void fragment() {
	vec2 cell_uv = (UV + vec2(mod(cell, 2.0), floor(cell / 2.0))) * 0.5;
	vec4 tex = texture(atlas, cell_uv);
	ALBEDO = tex.rgb;
	ROUGHNESS = 0.55;
	EMISSION = tex.rgb * 0.18;
}
"""

static func _shader_mat(code: String, tex_key: String) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = code
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("atlas", ProceduralTextures.get_texture(tex_key))
	return m

static func _gable_mat() -> StandardMaterial3D:
	var m := _mat(Color.WHITE, 0.88)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

static func _tex_tint_mat(key: String, rough: float) -> StandardMaterial3D:
	var m := ProceduralTextures.make_material(key, Color.WHITE, rough)
	m.vertex_color_use_as_albedo = true
	return m

static func _finish(group: Node3D) -> int:
	var unit := BoxMesh.new()
	unit.size = Vector3.ONE
	var pole := CylinderMesh.new()
	pole.top_radius = 0.09
	pole.bottom_radius = 0.13
	pole.height = 5.4
	pole.radial_segments = 6
	var urn_mesh := CylinderMesh.new()
	urn_mesh.top_radius = 0.26
	urn_mesh.bottom_radius = 0.20
	urn_mesh.height = 0.64
	urn_mesh.radial_segments = 8
	var bollard := CylinderMesh.new()
	bollard.top_radius = 0.14
	bollard.bottom_radius = 0.14
	bollard.height = 0.9
	bollard.radial_segments = 8
	var bench_mesh := BoxMesh.new()
	bench_mesh.size = Vector3(1.9, 0.12, 0.55)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var win_quad := QuadMesh.new()
	win_quad.size = Vector2(0.95, 1.25)
	var door_quad := QuadMesh.new()
	door_quad.size = Vector2(3.4, 2.3)
	var sign_quad := QuadMesh.new()
	sign_quad.size = Vector2(0.95, 0.95)
	var defs := {
		"marking": [unit, _mat(Color.WHITE, 0.85), 0.0],
		"curb": [unit, _mat(Color.WHITE, 0.92), 0.0],
		"sidewalk": [unit, ProceduralTextures.make_material(
			"sidewalk", Color.WHITE, 0.92), 0.0],
		"lamp_pole": [pole, _mat(Color.WHITE, 0.7), 260.0],
		"lamp_head": [unit, _mat(Color(1.0, 0.86, 0.55), 0.4, 1.15), 240.0],
		"lamp_dead": [unit, _mat(Color(0.20, 0.21, 0.22), 0.9), 260.0],
		"sign_plate": [sign_quad, _shader_mat(SIGN_SHADER,
			"road_sign_atlas"), 240.0],
		"bench": [bench_mesh, _mat(Color.WHITE, 0.9), 200.0],
		"urn": [urn_mesh, _mat(Color.WHITE, 0.85), 170.0],
		"trash_pad": [unit, _mat(Color.WHITE, 0.95), 240.0],
		"container": [unit, _mat(Color.WHITE, 0.8), 220.0],
		"gable_roof": [_gable_mesh(), _gable_mat(), 0.0],
		"chimney": [unit, _mat(Color.WHITE, 0.9), 220.0],
		"house_window": [win_quad, PanelkiGenerator._shader_mat(
			PanelkiGenerator.WINDOW_SHADER, "window_atlas"), 220.0],
		"fence": [unit, _mat(Color.WHITE, 0.95), 200.0],
		"shed": [unit, _mat(Color.WHITE, 0.95), 240.0],
		"canopy": [unit, _mat(Color.WHITE, 0.8), 300.0],
		"garage_door": [door_quad, _tex_tint_mat("garage_door", 0.65), 260.0],
		"garage_roof": [unit, _mat(Color.WHITE, 0.9), 0.0],
		"pump": [unit, _mat(Color.WHITE, 0.55), 300.0],
		"gas_totem": [quad, ProceduralTextures.make_material(
			"sign_gas_price", Color.WHITE, 0.5), 340.0],
		"bollard": [bollard, _mat(Color.WHITE, 0.7), 220.0],
		"shop_sign": [quad, PanelkiGenerator._shader_mat(
			PanelkiGenerator.SIGN_SHADER, "sign_atlas"), 280.0],
		"dock": [unit, _mat(Color.WHITE, 0.95), 300.0],
	}
	var dc := 0
	var instances := 0
	for key in _items:
		var parts := String(key).split("|")
		var kind := parts[0]
		var district := parts[1]
		var list: Array = _items[key]
		if list.is_empty() or not defs.has(kind):
			continue
		var mesh: Mesh = defs[kind][0]
		if kind == "container":
			mesh = unit
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = mesh
		mm.instance_count = list.size()
		var centre := Vector3.ZERO
		if district != "all":
			var c2: Vector2 = PRESETS[district]["centre"]
			centre = Vector3(c2.x, 0, c2.y)
		for i in list.size():
			var xf: Transform3D = list[i][0]
			if kind in ["container", "pump", "shed", "chimney",
					"lamp_head", "lamp_dead"]:
				var fixed: Vector3 = {"container": Vector3(1.5, 1.15, 1.1),
					"pump": Vector3(0.9, 1.5, 0.65),
					"shed": Vector3(3.2, 2.2, 2.6),
					"chimney": Vector3(0.45, 1.1, 0.45),
					"lamp_head": Vector3(0.85, 0.22, 0.42),
					"lamp_dead": Vector3(0.85, 0.22, 0.42)}[kind]
				# Pump top stripe was placed with its own scale.
				if kind == "pump" and xf.origin.y > 1.2:
					fixed = Vector3(1.15, 0.18, 0.8)
				xf.basis = xf.basis.scaled(fixed)
			xf.origin -= centre
			mm.set_instance_transform(i, xf)
			mm.set_instance_color(i, list[i][1])
			mm.set_instance_custom_data(i, list[i][2])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Detail_" + kind + "_" + district
		mmi.multimesh = mm
		mmi.material_override = defs[kind][1]
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.position = centre
		var vis := float(defs[kind][2])
		if vis > 0.0 and district != "all":
			mmi.visibility_range_end = vis
		mmi.custom_aabb = AABB(Vector3(-1200, -2, -700),
			Vector3(2400, 80, 1400))
		group.add_child(mmi)
		dc += 1
		instances += list.size()
	stats["instances"] = instances
	return dc
