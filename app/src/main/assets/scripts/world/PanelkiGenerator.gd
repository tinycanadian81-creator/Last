extends RefCounted
class_name PanelkiGenerator
# Procedural Soviet panel-block dressing (own work, no external assets):
# glazed/open balconies, AC units, antennas, entrances with canopies and
# benches, house-number plates, ground-floor shop signs + lit vitrines,
# panel seams, weather stains, lit/dark windows. Everything is collected
# into a handful of MultiMesh draw calls; building bodies, footprints,
# collisions and voxel destruction stay with the district builders.

static var stats: Dictionary = {}
static var _xf: Dictionary = {}
static var _signs: Array = [] # [Transform3D, size Vector3, tex_key]

# ONE facade grid for everything: texture panels, overlay windows,
# balconies, AC, entrances and shops all snap to these bays/floors.
# Facade textures carry NO baked windows (plain panel), so the overlay
# window in each bay is the only window and nothing can drift off-grid.
const FLOOR_H := 2.7
const BAY_W := 3.4
const WIN_Y0 := 1.55

static func grid_cols(bw: float) -> int:
	return maxi(2, int(round(bw / BAY_W)))

static func bay_x(bw: float, ci: int) -> float:
	var cols := grid_cols(bw)
	return -bw * 0.5 + bw * (float(ci) + 0.5) / float(cols)

static func window_y(fl: int) -> float:
	return WIN_Y0 + float(fl) * FLOOR_H

static func is_abandoned(seed_v: int) -> bool:
	return _roll(seed_v, 3, 5, 7) < 18

static func sections_for(bw: float) -> int:
	return clampi(int(bw / 12.0), 1, 4)

static func entrance_cols(bw: float) -> Array:
	var cols := grid_cols(bw)
	var out := []
	for si in sections_for(bw):
		var target := -bw * 0.5 + bw * (float(si) + 0.5) / float(sections_for(bw))
		var best := 0
		for ci in cols:
			if absf(bay_x(bw, ci) - target) < absf(bay_x(bw, best) - target):
				best = ci
		if not out.has(best):
			out.append(best)
	return out

static func has_shop(bw: float, floors: int, seed_v: int) -> bool:
	return floors >= 4 and bw >= 14.0 and _roll(seed_v, 11, 4, 2) < 55 and not is_abandoned(seed_v)

static func shop_cols(bw: float) -> Array:
	var cols := grid_cols(bw)
	var mid := cols / 2
	return [mid - 1, mid, mid + 1] if cols >= 5 else [mid]

const SHOP_SIGNS := ["sign_shop_produkty", "sign_shop_apteka", "sign_shop_cvety",
	"sign_shop_mebel", "sign_shop_svyaz", "sign_shop_hleb"]

static func reset() -> void:
	_xf = {"glaze": [], "rail": [], "ac": [], "antenna": [], "door": [],
		"canopy": [], "bench": [], "plate": [], "vitrine": [], "seam": [],
		"stain": [], "win_dark": [], "win_lit": [], "win_curtain": []}
	_signs = []
	stats = {"buildings": 0, "shops": 0, "entrances": 0, "glazed": 0,
		"lit_windows": 0, "abandoned": 0}

static func _local(centre: Vector2, yaw: float, lx: float, lz: float) -> Vector2:
	return Vector2(centre.x + cos(yaw) * lx + sin(yaw) * lz,
		centre.y - sin(yaw) * lx + cos(yaw) * lz)

static func _put(kind: String, centre: Vector2, yaw: float, lx: float, y: float, lz: float, scl: Vector3 = Vector3.ONE) -> void:
	var p := _local(centre, yaw, lx, lz)
	(_xf[kind] as Array).append(Transform3D(Basis(Vector3.UP, yaw).scaled(scl), Vector3(p.x, y, p.y)))

static func _roll(seed_v: int, a: int, b: int, c: int) -> int:
	return absi(seed_v * 31 + a * 17 + b * 7 + c * 13) % 100

# Dress one panel/khrushchevka block. street_side = +1/-1 local z side that
# faces the street (shops + numbers go there), 0 = both sides plain.
# with_windows: add window overlays (east GIS blocks); Avtozavod blocks
# already get windows/balconies from MiassCityBuilder, so only dressing.
static func decorate(centre: Vector2, bw: float, bd: float, floors: int,
		yaw: float, seed_v: int, street_side: float, with_windows: bool) -> void:
	if _xf.is_empty():
		reset()
	stats["buildings"] = int(stats["buildings"]) + 1
	var bh := float(floors) * FLOOR_H
	var abandoned := is_abandoned(seed_v)
	if abandoned:
		stats["abandoned"] = int(stats["abandoned"]) + 1
	var cols := grid_cols(bw)
	var sections := sections_for(bw)
	var ent_cols := entrance_cols(bw)
	var shp_cols := shop_cols(bw)
	var door_side0 := -street_side if street_side != 0.0 else 1.0
	for side_v in [-1.0, 1.0]:
		var side: float = side_v
		var face := bd * 0.5 * side
		# Panel seams: one horizontal joint per floor on each facade.
		for fl in range(1, floors):
			_put("seam", centre, yaw, 0.0, float(fl) * FLOOR_H, face + 0.04 * side, Vector3(bw, 1.0, 1.0))
		for fl in floors:
			var wy := window_y(fl)
			for ci in cols:
				var lx := bay_x(bw, ci)
				var r := _roll(seed_v, fl, ci, int(side + 2))
				var ground_blocked := fl == 0 and ((side == door_side0 and ent_cols.has(ci)) or (street_side != 0.0 and side == street_side and has_shop(bw, floors, seed_v) and shp_cols.has(ci)))
				if with_windows and not ground_blocked:
					var kind := "win_dark"
					if not abandoned and r < 26:
						kind = "win_lit"
						stats["lit_windows"] = int(stats["lit_windows"]) + 1
					elif r < 44:
						kind = "win_curtain"
					_put(kind, centre, yaw, lx, wy, face + 0.09 * side)
				# Balconies above ground floor on a checker of columns.
				if fl > 0 and (ci + seed_v) % 3 == 0:
					var bz := face + 0.52 * side
					if r < 45 and not abandoned:
						_put("glaze", centre, yaw, lx, wy - 0.05, bz)
						stats["glazed"] = int(stats["glazed"]) + 1
					else:
						_put("rail", centre, yaw, lx, wy - 0.55, bz + 0.38 * side)
				# AC unit under some windows.
				if fl > 0 and r >= 70 and r < 84 and not abandoned:
					_put("ac", centre, yaw, lx + 0.75, wy - 0.95, face + 0.24 * side)
		# Weather stains running down the facade.
		for si in 3:
			if _roll(seed_v, si, 9, int(side + 2)) < 60:
				var sx := bay_x(bw, si * maxi(1, cols / 3)) + bw / float(cols) * 0.5
				_put("stain", centre, yaw, sx, bh * 0.62, face + 0.05 * side, Vector3(0.55, bh * 0.55, 1.0))
	# Entrances per section on the courtyard side, benches beside doors.
	var door_side := -street_side if street_side != 0.0 else 1.0
	for s in sections:
		var lx := bay_x(bw, ent_cols[s])
		_put("door", centre, yaw, lx, 1.15, bd * 0.5 * door_side + 0.10 * door_side)
		_put("canopy", centre, yaw, lx, 2.45, bd * 0.5 * door_side + 0.65 * door_side)
		_put("bench", centre, yaw, lx + 1.9, 0.45, bd * 0.5 * door_side + 1.15 * door_side)
		stats["entrances"] = int(stats["entrances"]) + 1
	# Roof antennas.
	for ai in 2:
		_put("antenna", centre, yaw, -bw * 0.3 + float(ai) * bw * 0.55, bh + 1.6, 0.0)
	# House-number plate + ground-floor shop on the street side.
	if street_side != 0.0:
		_put("plate", centre, yaw, bay_x(bw, 0), window_y(1) + 0.95, bd * 0.5 * street_side + 0.10 * street_side)
		if has_shop(bw, floors, seed_v):
			var bay_w: float = bw / float(cols)
			var sign_w := bay_w * float(shp_cols.size())
			var shop_cx := bay_x(bw, shp_cols[shp_cols.size() / 2])
			var sp := _local(centre, yaw, shop_cx, bd * 0.5 * street_side + 0.16 * street_side)
			var sign_yaw := yaw if street_side > 0.0 else yaw + PI
			_signs.append([Transform3D(Basis(Vector3.UP, sign_yaw), Vector3(sp.x, 3.05, sp.y)),
				Vector3(sign_w, 0.95, 0.14), SHOP_SIGNS[absi(seed_v) % SHOP_SIGNS.size()]])
			for vi in shp_cols:
				_put("vitrine", centre, yaw, bay_x(bw, vi),
					1.25, bd * 0.5 * street_side + 0.12 * street_side)
			stats["shops"] = int(stats["shops"]) + 1

static func _mat(col: Color, rough: float = 0.85, emission: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	if col.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = emission
	return m

static func finish(parent: Node3D) -> int:
	var defs := {
		"glaze": [Vector3(1.7, 1.3, 0.6), _mat(Color(0.35, 0.48, 0.55, 0.92), 0.25)],
		"rail": [Vector3(2.0, 0.55, 0.08), _mat(Color(0.30, 0.32, 0.34), 0.7)],
		"ac": [Vector3(0.85, 0.6, 0.35), _mat(Color(0.82, 0.84, 0.85), 0.7)],
		"antenna": [Vector3(0.07, 2.6, 0.07), _mat(Color(0.25, 0.26, 0.28), 0.6)],
		"door": [Vector3(1.3, 2.3, 0.16), _mat(Color(0.16, 0.28, 0.30), 0.8)],
		"canopy": [Vector3(2.4, 0.14, 1.4), _mat(Color(0.42, 0.44, 0.46), 0.8)],
		"bench": [Vector3(1.9, 0.12, 0.55), _mat(Color(0.38, 0.27, 0.17), 0.9)],
		"plate": [Vector3(0.85, 0.6, 0.1), _mat(Color(0.10, 0.22, 0.48), 0.55, 0.25)],
		"vitrine": [Vector3(2.4, 1.8, 0.12), _mat(Color(0.80, 0.58, 0.30), 0.3, 0.55)],
		"seam": [Vector3(1.0, 0.07, 0.05), _mat(Color(0.32, 0.31, 0.29), 0.95)],
		"stain": [Vector3(0.7, 1.0, 0.04), _mat(Color(0.30, 0.29, 0.26, 0.28), 0.95)],
		"win_dark": [Vector3(1.0, 1.2, 0.12), _mat(Color(0.08, 0.11, 0.14), 0.25)],
		"win_lit": [Vector3(1.0, 1.2, 0.12), _mat(Color(1.0, 0.84, 0.48), 0.4, 1.65)],
		"win_curtain": [Vector3(1.0, 1.2, 0.12), _mat(Color(0.45, 0.44, 0.38), 0.7, 0.1)],
	}
	# Seam/stain instances stretch to facade size via per-instance scale:
	# stored unit width, scaled here is not possible post-hoc, so seams use
	# a wide box and stains a tall one (clamped by facade in decorate).
	defs["seam"][0] = Vector3(1.0, 0.07, 0.05)
	defs["stain"][0] = Vector3(0.7, 1.0, 0.04)
	var draw_calls := 0
	for kind in defs:
		var list: Array = _xf.get(kind, [])
		if list.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		var unit := BoxMesh.new()
		unit.size = defs[kind][0]
		mm.mesh = unit
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Panelki_" + kind
		mmi.multimesh = mm
		mmi.material_override = defs[kind][1]
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = 300.0
		parent.add_child(mmi)
		draw_calls += 1
		stats[kind] = list.size()
	var by_tex: Dictionary = {}
	for s in _signs:
		if not by_tex.has(s[2]):
			by_tex[s[2]] = []
		var xf: Transform3D = s[0]
		xf.basis = xf.basis.scaled(s[1])
		(by_tex[s[2]] as Array).append(xf)
	for tex_key in by_tex:
		var list2: Array = by_tex[tex_key]
		var mm2 := MultiMesh.new()
		mm2.transform_format = MultiMesh.TRANSFORM_3D
		# Quad, not box: box-face UVs cropped the banner text.
		var unit2 := QuadMesh.new()
		unit2.size = Vector2.ONE
		mm2.mesh = unit2
		mm2.instance_count = list2.size()
		for i in list2.size():
			mm2.set_instance_transform(i, list2[i])
		var mmi2 := MultiMeshInstance3D.new()
		mmi2.name = "Panelki_sign"
		mmi2.multimesh = mm2
		mmi2.material_override = ProceduralTextures.make_material(tex_key, Color.WHITE, 0.5)
		mmi2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi2.visibility_range_end = 300.0
		parent.add_child(mmi2)
		draw_calls += 1
	stats["draw_calls"] = draw_calls
	return draw_calls
