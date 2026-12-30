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
		"stain": [], "win_dark": [], "win_lit": [], "win_curtain": [],
		"win_tv": [], "sill": [], "balcony_slab": [], "balcony_side": [],
		"laundry": [], "plinth": [], "cornice": [], "pipe": [], "step": [],
		"lamp": [], "notice": [], "awning": [], "shop_door": [], "poster": [],
		"vent": [], "ac_front": []}
	_signs = []
	stats = {"buildings": 0, "shops": 0, "entrances": 0, "glazed": 0,
		"lit_windows": 0, "abandoned": 0, "detail_instances": 0}

static func _local(centre: Vector2, yaw: float, lx: float, lz: float) -> Vector2:
	return Vector2(centre.x + cos(yaw) * lx + sin(yaw) * lz,
		centre.y - sin(yaw) * lx + cos(yaw) * lz)

static func _put(kind: String, centre: Vector2, yaw: float, lx: float, y: float, lz: float, scl: Vector3 = Vector3.ONE) -> void:
	var p := _local(centre, yaw, lx, lz)
	(_xf[kind] as Array).append(Transform3D(Basis(Vector3.UP, yaw).scaled(scl), Vector3(p.x, y, p.y)))

# Textured quads face +Z locally; flip on the far facade.
static func _put_face(kind: String, centre: Vector2, yaw: float, lx: float, y: float, lz: float, side: float) -> void:
	var p := _local(centre, yaw, lx, lz)
	var fyaw := yaw if side > 0.0 else yaw + PI
	(_xf[kind] as Array).append(Transform3D(Basis(Vector3.UP, fyaw), Vector3(p.x, y, p.y)))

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
	# Plinth, cornice band, corner drainpipes, roof vents.
	for side_v2 in [-1.0, 1.0]:
		var sd: float = side_v2
		_put("plinth", centre, yaw, 0.0, 0.42, bd * 0.5 * sd + 0.07 * sd, Vector3(bw, 1.0, 1.0))
		_put("cornice", centre, yaw, 0.0, bh - 0.22, bd * 0.5 * sd + 0.10 * sd, Vector3(bw, 1.0, 1.0))
		_put("pipe", centre, yaw, bw * 0.5 - 0.35, bh * 0.5, bd * 0.5 * sd + 0.18 * sd, Vector3(1.0, bh, 1.0))
	_put("vent", centre, yaw, -bw * 0.22, bh + 0.55, bd * 0.18)
	_put("vent", centre, yaw, bw * 0.26, bh + 0.55, -bd * 0.16)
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
					if not abandoned and r < 18:
						kind = "win_lit"
						stats["lit_windows"] = int(stats["lit_windows"]) + 1
					elif not abandoned and r < 26:
						kind = "win_tv"
						stats["lit_windows"] = int(stats["lit_windows"]) + 1
					elif r < 46:
						kind = "win_curtain"
					_put_face(kind, centre, yaw, lx, wy, face + 0.10 * side, side)
					_put("sill", centre, yaw, lx, wy - 0.78, face + 0.16 * side)
				# Balconies above ground floor on a checker of columns.
				if fl > 0 and (ci + seed_v) % 3 == 0:
					var bz := face + 0.52 * side
					_put("balcony_slab", centre, yaw, lx, wy - 0.92, bz)
					_put("balcony_side", centre, yaw, lx - 1.02, wy - 0.42, bz)
					_put("balcony_side", centre, yaw, lx + 1.02, wy - 0.42, bz)
					if r < 45 and not abandoned:
						_put_face("glaze", centre, yaw, lx, wy - 0.12, bz + 0.44 * side, side)
						stats["glazed"] = int(stats["glazed"]) + 1
					else:
						_put_face("rail", centre, yaw, lx, wy - 0.48, bz + 0.44 * side, side)
						if not abandoned and r >= 82:
							_put_face("laundry", centre, yaw, lx, wy - 0.30, bz + 0.50 * side, side)
				# AC unit under some windows.
				if fl > 0 and r >= 70 and r < 84 and not abandoned:
					_put("ac", centre, yaw, lx + 0.75, wy - 0.95, face + 0.24 * side)
					_put_face("ac_front", centre, yaw, lx + 0.75, wy - 0.95, face + 0.43 * side, side)
		# Weather stains running down the facade.
		for si in 3:
			if _roll(seed_v, si, 9, int(side + 2)) < 60:
				var sx := bay_x(bw, si * maxi(1, cols / 3)) + bw / float(cols) * 0.5
				_put("stain", centre, yaw, sx, bh * 0.62, face + 0.05 * side, Vector3(0.55, bh * 0.55, 1.0))
	# Entrances per section on the courtyard side, benches beside doors.
	var door_side := -street_side if street_side != 0.0 else 1.0
	for s in sections:
		var lx := bay_x(bw, ent_cols[s])
		_put_face("door", centre, yaw, lx, 1.15, bd * 0.5 * door_side + 0.10 * door_side, door_side)
		_put("canopy", centre, yaw, lx, 2.45, bd * 0.5 * door_side + 0.65 * door_side)
		_put("step", centre, yaw, lx, 0.14, bd * 0.5 * door_side + 0.55 * door_side)
		_put("lamp", centre, yaw, lx + 0.95, 2.62, bd * 0.5 * door_side + 0.22 * door_side)
		_put_face("notice", centre, yaw, lx - 1.15, 1.55, bd * 0.5 * door_side + 0.10 * door_side, door_side)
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
				_put_face("vitrine", centre, yaw, bay_x(bw, vi),
					1.25, bd * 0.5 * street_side + 0.12 * street_side, street_side)
			_put("awning", centre, yaw, shop_cx, 2.42, bd * 0.5 * street_side + 0.55 * street_side, Vector3(sign_w, 1.0, 1.0))
			_put_face("poster", centre, yaw, bay_x(bw, shp_cols[0]) - bay_w * 0.5, 1.35, bd * 0.5 * street_side + 0.12 * street_side, street_side)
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

static func _tex_mat_emissive(tex_key: String, energy: float) -> StandardMaterial3D:
	var m := ProceduralTextures.make_material(tex_key, Color(0.72, 0.68, 0.62), 0.45)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.82, 0.50)
	m.emission_texture = ProceduralTextures.get_texture(tex_key)
	m.emission_energy_multiplier = energy
	return m

static func finish(parent: Node3D) -> int:
	var defs := {
		"glaze": [Vector3(2.05, 1.55, 0.05), ProceduralTextures.make_material("balcony_glaze", Color.WHITE, 0.35)],
		"rail": [Vector3(2.05, 0.85, 0.05), ProceduralTextures.make_material("balcony_rail", Color.WHITE, 0.7)],
		"balcony_slab": [Vector3(2.15, 0.16, 0.95), _mat(Color(0.55, 0.53, 0.48), 0.9)],
		"balcony_side": [Vector3(0.10, 0.95, 0.90), _mat(Color(0.60, 0.57, 0.50), 0.9)],
		"laundry": [Vector3(1.5, 0.75, 0.04), ProceduralTextures.make_material("laundry_tex", Color.WHITE, 0.9)],
		"sill": [Vector3(1.45, 0.10, 0.28), _mat(Color(0.72, 0.70, 0.64), 0.85)],
		"plinth": [Vector3(1.0, 0.85, 0.14), _mat(Color(0.38, 0.36, 0.33), 0.95)],
		"cornice": [Vector3(1.0, 0.34, 0.20), _mat(Color(0.78, 0.74, 0.66), 0.88)],
		"pipe": [Vector3(0.16, 1.0, 0.16), _mat(Color(0.42, 0.38, 0.34), 0.8)],
		"step": [Vector3(2.0, 0.28, 1.1), _mat(Color(0.52, 0.50, 0.46), 0.95)],
		"lamp": [Vector3(0.28, 0.20, 0.28), _mat(Color(1.0, 0.82, 0.45), 0.4, 1.4)],
		"notice": [Vector3(0.75, 0.95, 0.04), ProceduralTextures.make_material("notice_tex", Color.WHITE, 0.85)],
		"awning": [Vector3(1.0, 0.10, 1.15), _mat(Color(0.55, 0.24, 0.20), 0.85)],
		"poster": [Vector3(0.85, 1.25, 0.04), ProceduralTextures.make_material("poster_tex", Color.WHITE, 0.85)],
		"vent": [Vector3(0.65, 1.1, 0.65), _mat(Color(0.55, 0.56, 0.57), 0.8)],
		"ac_front": [Vector3(0.85, 0.6, 0.04), ProceduralTextures.make_material("ac_tex", Color.WHITE, 0.7)],
		"ac": [Vector3(0.85, 0.6, 0.35), _mat(Color(0.82, 0.84, 0.85), 0.7)],
		"antenna": [Vector3(0.07, 2.6, 0.07), _mat(Color(0.25, 0.26, 0.28), 0.6)],
		"door": [Vector3(1.3, 2.3, 0.05), ProceduralTextures.make_material("door_tex", Color.WHITE, 0.8)],
		"canopy": [Vector3(2.4, 0.14, 1.4), _mat(Color(0.42, 0.44, 0.46), 0.8)],
		"bench": [Vector3(1.9, 0.12, 0.55), _mat(Color(0.38, 0.27, 0.17), 0.9)],
		"plate": [Vector3(0.85, 0.6, 0.1), _mat(Color(0.10, 0.22, 0.48), 0.55, 0.25)],
		"vitrine": [Vector3(2.6, 1.9, 0.05), _tex_mat_emissive("vitrine_tex", 0.35)],
		"seam": [Vector3(1.0, 0.07, 0.05), _mat(Color(0.32, 0.31, 0.29), 0.95)],
		"stain": [Vector3(0.7, 1.0, 0.04), _mat(Color(0.30, 0.29, 0.26, 0.28), 0.95)],
		"win_dark": [Vector3(1.3, 1.5, 0.05), ProceduralTextures.make_material("win_dark_tex", Color.WHITE, 0.3)],
		"win_lit": [Vector3(1.3, 1.5, 0.05), _tex_mat_emissive("win_lit_tex", 0.55)],
		"win_tv": [Vector3(1.3, 1.5, 0.05), _tex_mat_emissive("win_tv_tex", 0.5)],
		"win_curtain": [Vector3(1.3, 1.5, 0.05), ProceduralTextures.make_material("win_curtain_tex", Color.WHITE, 0.7)],
	}
	# Seam/stain instances stretch to facade size via per-instance scale:
	# stored unit width, scaled here is not possible post-hoc, so seams use
	# a wide box and stains a tall one (clamped by facade in decorate).
	defs["seam"][0] = Vector3(1.0, 0.07, 0.05)
	defs["stain"][0] = Vector3(0.7, 1.0, 0.04)
	var quad_kinds := {"glaze": 1, "rail": 1, "laundry": 1, "notice": 1,
		"poster": 1, "ac_front": 1, "door": 1, "vitrine": 1,
		"win_dark": 1, "win_lit": 1, "win_tv": 1, "win_curtain": 1}
	var draw_calls := 0
	var detail_instances := 0
	for kind in defs:
		var list: Array = _xf.get(kind, [])
		if list.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		if quad_kinds.has(kind):
			var quad := QuadMesh.new()
			quad.size = Vector2(defs[kind][0].x, defs[kind][0].y)
			mm.mesh = quad
		else:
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
		detail_instances += list.size()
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
	stats["detail_instances"] = detail_instances
	return draw_calls
