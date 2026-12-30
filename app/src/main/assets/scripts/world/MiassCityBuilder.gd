extends RefCounted
class_name MiassCityBuilder

## Real Miass district (Avtozavod), rebuilt from OpenStreetMap footprints
## (© OpenStreetMap contributors, ODbL) and street photos.
##
## Anchor: Palace of Culture of Automobile Builders,
## 55.059283 N, 60.108967 E (prospekt Avtozavodtsev 21).
## The real district runs south->north: DK -> prospekt Avtozavodtsev ->
## Predzavodskaya square with the ZiS-5V monument -> UralAZ plant
## management. For the game's west->east route (base -> village -> city)
## the whole district is rotated 90 degrees, so real north points to
## game west: the player meets the plant/ZiS first and finishes at the
## DK plaza, and the DK portico faces the avenue and the camera.
## Relative positions of streets and buildings are preserved.
## Map scale: 1 game metre = ~4.5 real metres (SCALE = 0.22).
## Landmark footprints follow OSM; housing is simplified to oriented
## slabs at the real centres with real lengths and floor counts.

const SCALE := 0.22
const DK_LAT := 55.059283
const DK_LON := 60.108967
# Game position of the DK anchor point (real east=0, north=0).
const ORIGIN_X := 88.0
const ORIGIN_Z := -8.0

# Simplified housing from OSM footprints:
# [east_m, north_m, length_m, width_m, long_axis_deg, floors]
# east/north are metres from the DK anchor; angle is the long axis
# in real compass terms (0 = east-west, 90 = north-south).
const REAL_BUILDINGS := [
	[-55, -150, 38, 14, 90, 3], # проспект Автозаводцев 25
	[-113, -144, 82, 15, 90, 3], # проспект Автозаводцев 22
	[212, -143, 41, 29, 0, 3], # улица Романенко 35
	[-157, -139, 38, 15, -90, 2], # улица Калинина 29
	[15, -122, 37, 19, 90, 2], # улица Тухачевского 12А
	[55, -122, 37, 14, 90, 3], # улица Тухачевского 10
	[-256, -87, 38, 32, -90, 3], # улица 8 Июля 9А
	[-41, -87, 62, 58, 0, 3], # проспект Автозаводцев 23
	[79, -85, 34, 15, 0, 2], # улица Тухачевского 6
	[27, -84, 36, 15, 0, 2], # улица Тухачевского 4
	[289, -64, 76, 47, 0, 5], # улица Романенко 23
	[-118, -50, 83, 29, -86, 4], # проспект Автозаводцев 20
	[-170, 21, 34, 20, 0, 2], # улица Калинина 21
	[-223, 29, 53, 49, 0, 3], # улица Калинина 10
	[-292, 39, 65, 24, 90, 3], # улица 8 Июля 7А
	[-116, 48, 83, 29, 86, 4], # проспект Автозаводцев 18
	[-177, 59, 36, 15, 90, 2], # улица Калинина 19
	[-37, 77, 65, 39, -4, 3], # проспект Автозаводцев 19
	[29, 81, 36, 15, 0, 2], # улица Тухачевского 1
	[73, 81, 35, 16, 0, 2], # улица Тухачевского 3
	[6, 117, 34, 14, -90, 2], # улица Тухачевского 7
	[313, 122, 83, 65, 90, 5], # Орловская улица 14
	[-55, 137, 52, 15, 90, 3], # проспект Автозаводцев 17
	[214, 139, 96, 13, 90, 5], # улица Романенко 11
	[-112, 144, 82, 15, 90, 3], # проспект Автозаводцев 16
	[67, 171, 70, 14, 90, 3], #
	[35, 172, 52, 26, 90, 3], # улица Тухачевского 7А
	[152, 176, 70, 27, -75, 3], # улица Романенко 12
	[-168, 200, 46, 41, -90, 2], # улица Калинина 13
	[-54, 207, 52, 15, 90, 3], # проспект Автозаводцев 15
	[-111, 234, 69, 18, 90, 3], # проспект Автозаводцев 14
	[63, 236, 36, 16, -25, 2], # Орловская улица 6
	[-158, 240, 48, 18, 0, 2], # Орловская улица 2
	[-47, 254, 36, 36, 0, 3], # проспект Автозаводцев 13
	[11, 255, 42, 16, -13, 2], # Орловская улица 4
	[98, 259, 50, 17, -25, 3], # Орловская улица 11
	[49, 282, 37, 17, -25, 3], # Орловская улица 9
	[185, 288, 69, 20, 65, 6], # улица Романенко 8
	[-116, 300, 38, 33, 0, 3], # проспект Автозаводцев 12
	[-47, 300, 38, 32, 0, 3], # проспект Автозаводцев 11
	[90, 313, 87, 42, -25, 3], # улица Инструментальщиков 5
	[-297, 323, 67, 14, -90, 5], # улица 8 Июля 5
	[-250, 323, 67, 13, -90, 5], # Орловская улица 1
	[26, 354, 64, 13, 66, 5], # улица Инструментальщиков 6
	[-55, 371, 73, 14, 90, 5], # проспект Автозаводцев 9
	[-172, 374, 41, 14, 0, 2], # проспект Автозаводцев
	[-108, 394, 68, 14, 90, 5], # проспект Автозаводцев 10
	[238, 398, 107, 14, 65, 6], # улица Романенко 4
	[108, 405, 84, 14, 64, 6], # улица Инструментальщиков 3
	[-297, 423, 66, 14, -90, 5], # улица 8 Июля 3
	[64, 435, 64, 12, 66, 5], # улица Инструментальщиков 4
	[-151, 448, 42, 14, -90, 2], # проспект Автозаводцев 8А
	[-109, 457, 39, 18, -90, 3], # проспект Автозаводцев 8
	[57, 515, 52, 29, -90, 6], # улица Победы 4
	[-53, 516, 72, 12, 90, 5], # проспект Автозаводцев 5
	[-251, 519, 69, 14, -90, 5], # Предзаводская площадь 7
	[-202, 519, 68, 12, -90, 5], # Предзаводская площадь 5
	[-154, 519, 68, 13, -90, 5], # Предзаводская площадь 3
	[-107, 519, 68, 12, -90, 5], # проспект Автозаводцев 6
	[18, 535, 53, 50, -90, 6], # улица Победы 2
	[154, 553, 41, 22, -25, 6], # улица Победы 7
	[232, 593, 51, 49, -25, 6], # улица Победы 13
	[174, 622, 30, 23, -24, 2], # улица Победы 5А
	[100, 630, 86, 28, 90, 2], # Предзаводская площадь 1
	[197, 678, 51, 12, 89, 2], # улица Победы 1
	[-290, 689, 48, 31, -90, 2], #
	[107, 722, 35, 19, 89, 2], # Предзаводская площадь 4
]

static func real_to_game(east_m: float, north_m: float) -> Vector2:
	return Vector2(ORIGIN_X - north_m * SCALE, ORIGIN_Z - east_m * SCALE)

static func build(world_root: Node3D, voxel_sys: Node, physics: Node, foliage: Node, effects: Node) -> Dictionary:
	var group := Node3D.new()
	group.name = "MiassAvtozavodDistrict"
	world_root.add_child(group)

	var mats := {
		"prospekt": ExternalAssetLoader.make_road_material("road_2x2", "asphalt_prospekt", Vector2(30.0, 1.0), 0.72),
		"avenue": ExternalAssetLoader.make_road_material("road_main", "asphalt_avenue", Vector2(26.0, 1.0), 0.76),
		"asphalt": ExternalAssetLoader.make_road_material("road_yard", "asphalt", Vector2(16.0, 10.0), 0.84),
		"sidewalk": ProceduralTextures.make_material("sidewalk", Color.WHITE, 0.88, 0.02, Vector2(30.0, 30.0)),
		"xwalk": ProceduralTextures.make_material("crosswalk", Color.WHITE, 0.78, 0.02, Vector2(1.0, 1.0)),
		"grass": ExternalAssetLoader.make_road_material("grass_real", "grass", Vector2(10.0, 10.0), 0.92),
		"concrete": ProceduralTextures.make_material("panel_concrete", Color(0.92, 0.92, 0.90), 0.86, 0.04, Vector2(4.0, 2.0)),
		"soviet": ProceduralTextures.make_material("panel_soviet", Color(1.05, 1.03, 0.98), 0.84, 0.02, Vector2(4.0, 3.0)),
		"brick": ProceduralTextures.make_material("brick_red", Color.WHITE, 0.85, 0.02, Vector2(4.0, 2.0)),
		"ochre": ProceduralTextures.make_material("brick_ochre", Color(1.08, 0.98, 0.86), 0.84, 0.02, Vector2(4.0, 2.0)),
		"metal": ProceduralTextures.make_material("corrugated_metal", Color.WHITE, 0.52, 0.38, Vector2(6.0, 3.0)),
		"dk_wall": _mat(Color(0.78, 0.66, 0.50), 0.82),
		"dk_trim": _mat(Color(0.62, 0.38, 0.26), 0.80),
		"dk_column": _mat(Color(0.88, 0.84, 0.76), 0.78),
		"plant_wall": _mat(Color(0.82, 0.83, 0.82), 0.80),
		"plant_trim": _mat(Color(0.16, 0.38, 0.40), 0.62, 0.15),
		"granite": _mat(Color(0.36, 0.37, 0.40), 0.70),
		"granite_dark": _mat(Color(0.22, 0.23, 0.26), 0.72),
		"zis_green": _mat(Color(0.20, 0.34, 0.20), 0.58, 0.18),
		"dark": _mat(Color(0.12, 0.13, 0.15), 0.66, 0.30),
		"glass": _mat(Color(0.10, 0.16, 0.22), 0.24, 0.35),
		"orange": _mat(Color(0.92, 0.45, 0.12), 0.60),
		"white": _mat(Color(0.90, 0.90, 0.88), 0.76),
	}

	var road_meshes: Array[MeshInstance3D] = []
	_build_roads(group, mats, road_meshes)
	_build_parks_and_plazas(group, mats)

	var dark_win: Array[Transform3D] = []
	var lit_win: Array[Transform3D] = []
	_build_dk(group, physics, mats, dark_win, lit_win)
	_build_dk_square(group, mats)
	_build_plant_management(group, physics, mats, dark_win, lit_win)
	_build_zis_monument(group, physics, mats)
	_build_industrial(group, physics, effects, mats)
	PanelkiGenerator.reset()
	var housing_count := _build_residential(group, voxel_sys, effects, mats, physics)
	_place_shops(group, physics)
	_build_street_furniture(group, foliage, mats)
	_build_courtyards_garages(group, physics, mats)
	_build_river_bridge(group, physics, mats)
	_build_east_district(group, physics, mats)
	PanelkiGenerator.finish(group)

	# Landmark windows in two batched draw calls.
	var mat_w_dark := StandardMaterial3D.new()
	mat_w_dark.albedo_color = Color(0.08, 0.11, 0.14)
	mat_w_dark.roughness = 0.25
	_make_mm(Vector3(0.85, 1.15, 0.12), mat_w_dark, dark_win, group)
	var mat_w_lit := StandardMaterial3D.new()
	mat_w_lit.albedo_color = Color(1.0, 0.84, 0.48)
	mat_w_lit.emission_enabled = true
	mat_w_lit.emission = Color(1.0, 0.78, 0.34)
	mat_w_lit.emission_energy_multiplier = 1.5
	_make_mm(Vector3(0.85, 1.15, 0.12), mat_w_lit, lit_win, group)

	return {
		"group": group,
		"road_meshes": road_meshes,
		# KamAZ stop on prospekt Avtozavodtsev by Predzavodskaya square,
		# in front of the ZiS-5V monument / plant management.
		"factory_pickup": Vector3(-72.0, 0.0, 0.0),
		"factory_directors_pos": Vector3(-80.0, 0.0, 2.0),
		# Outpost / finale site: the DK plaza at the east end of the avenue.
		"skver_outpost_pos": Vector3(88.0, 0.0, 3.0),
		"dk_pos": Vector3(88.0, 0.0, -13.0),
		"zis_pos": Vector3(-59.0, 0.0, -9.0),
		"plant_pos": Vector3(-85.0, 0.0, 28.0),
		"housing_count": housing_count,
		"district_scale": SCALE,
		"dk_lat": DK_LAT,
		"dk_lon": DK_LON,
	}

# ---------------------------------------------------------------- roads

static func _build_roads(group: Node3D, mats: Dictionary, road_meshes: Array[MeshInstance3D]) -> void:
	# Prospekt Avtozavodtsev: the district spine, west-east in game space.
	var prospekt := _add_box(group, Vector3(-2.0, 0.025, 0.0), Vector3(300.0, 0.07, 17.0), mats["prospekt"], 0.0, false)
	road_meshes.append(prospekt)
	# Streets parallel to the prospekt (real east offsets):
	# 8 Iyulya, Kalinina | Romanenko, Orlovskaya/Pobedy side.
	for east in [-300.0, -210.0, 120.0, 230.0, 330.0]:
		var c := real_to_game(east, 360.0)
		var st := _add_box(group, Vector3(c.x, 0.02, c.y), Vector3(272.0, 0.06, 11.0), mats["avenue"], 0.0, false)
		road_meshes.append(st)
	# Cross streets (real north offsets): Tukhachevskogo, Orlovskaya,
	# Instrumentalshchikov area, Predzavodskaya square approach.
	for north in [-70.0, 90.0, 285.0, 470.0, 590.0, 735.0]:
		var c := real_to_game(0.0, north)
		var st := _add_box(group, Vector3(c.x, 0.021, c.y), Vector3(196.0, 0.06, 11.5), mats["avenue"], PI * 0.5, false)
		road_meshes.append(st)
	# Diagonal Instrumentalshchikov street (NE housing blocks).
	var d0 := real_to_game(20.0, 470.0)
	var d1 := real_to_game(200.0, 295.0)
	var dmid := (d0 + d1) * 0.5
	var dlen := d0.distance_to(d1)
	var dyaw := atan2(-(d1.y - d0.y), d1.x - d0.x)
	var diag := _add_box(group, Vector3(dmid.x, 0.019, dmid.y), Vector3(dlen, 0.06, 11.0), mats["avenue"], dyaw, false)
	road_meshes.append(diag)
	# Plant entrance drive south from the prospekt.
	var drive := _add_box(group, Vector3(-76.0, 0.022, 29.0), Vector3(60.0, 0.06, 10.0), mats["asphalt"], PI * 0.5, false)
	road_meshes.append(drive)
	# Crosswalks at the DK, Orlovskaya and Predzavodskaya junctions.
	for cx in [-70.0, 25.0, 80.0, 96.0]:
		_add_box(group, Vector3(cx, 0.035, 0.0), Vector3(3.0, 0.08, 16.2), mats["xwalk"], 0.0, false)
	# Sidewalk ribbons along the prospekt.
	for sz in [-10.1, 10.1]:
		_add_box(group, Vector3(-2.0, 0.018, sz), Vector3(292.0, 0.05, 3.2), mats["sidewalk"], 0.0, false)

static func _build_parks_and_plazas(group: Node3D, mats: Dictionary) -> void:
	# DK plaza in front of the portico (south of the DK in game space).
	_add_box(group, Vector3(88.0, 0.02, 1.5), Vector3(30.0, 0.05, 9.0), mats["sidewalk"], 0.0, false)
	# Skver 250-letiya Miassa behind/east of the DK (north in game space).
	_add_box(group, Vector3(88.0, 0.015, -38.0), Vector3(28.0, 0.05, 28.0), mats["grass"], 0.0, false)
	_add_box(group, Vector3(88.0, 0.03, -38.0), Vector3(24.0, 0.05, 3.0), mats["sidewalk"], 0.0, false)
	_add_box(group, Vector3(88.0, 0.03, -38.0), Vector3(3.0, 0.05, 24.0), mats["sidewalk"], 0.0, false)
	# Predzavodskaya square: paved memorial park around the ZiS-5V.
	_add_box(group, Vector3(-57.0, 0.015, -9.0), Vector3(28.0, 0.05, 26.0), mats["grass"], 0.0, false)
	_add_box(group, Vector3(-57.0, 0.03, -9.0), Vector3(20.0, 0.05, 15.0), mats["sidewalk"], 0.0, false)
	var sign := _add_box(group, Vector3(-43.5, 1.15, 2.5), Vector3(7.5, 1.15, 0.22),
		ProceduralTextures.make_material("sign_predzavodskaya", Color.WHITE, 0.55), PI, false)
	sign.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for px in [-46.5, -40.5]:
		_add_box(group, Vector3(px, 0.55, 2.5), Vector3(0.18, 1.1, 0.18), mats["dark"], 0.0, false)
	# Plant yard and parking in front of the management building.
	_add_box(group, Vector3(-102.0, 0.015, 28.0), Vector3(38.0, 0.05, 62.0), mats["asphalt"], 0.0, false)
	_add_box(group, Vector3(-78.0, 0.018, 12.0), Vector3(9.0, 0.05, 20.0), mats["sidewalk"], 0.0, false)

# ---------------------------------------------------------------- DK

static func _build_dk(group: Node3D, physics: Node, mats: Dictionary, dark_win: Array[Transform3D], lit_win: Array[Transform3D]) -> void:
	# OSM footprint: 80x78 m real -> ~18x17 game m, facade to the avenue.
	var cx := 88.0
	var fz := -4.0 # facade plane (south side, facing the prospekt)
	# Side wings (lower, arched ground floor in photos).
	for wx in [81.5, 94.5]:
		_add_box(group, Vector3(wx, 3.6, -12.0), Vector3(5.4, 7.2, 13.0), mats["dk_wall"])
		_add_box(group, Vector3(wx, 7.4, -12.0), Vector3(5.8, 0.4, 13.4), mats["granite_dark"])
		physics.register_box(wx, -12.0, 2.8, 6.6, 7.2)
	# Central block and rear stage hall / fly tower.
	_add_box(group, Vector3(cx, 5.0, -13.0), Vector3(9.6, 10.0, 15.0), mats["dk_wall"])
	_add_box(group, Vector3(cx, 7.0, -19.0), Vector3(8.0, 14.0, 6.0), mats["ochre"])
	_add_box(group, Vector3(cx, 14.25, -19.0), Vector3(8.4, 0.5, 6.4), mats["dk_trim"])
	physics.register_box(cx, -13.0, 4.9, 7.6, 10.0)
	# Portico: 8 columns, entablature with the name, triangular pediment.
	for i in 8:
		var col_x := cx - 5.25 + float(i) * 1.5
		_add_cyl(group, Vector3(col_x, 4.4, fz - 0.7), 0.34, 8.8, mats["dk_column"])
		_add_box(group, Vector3(col_x, 8.95, fz - 0.7), Vector3(0.85, 0.35, 0.85), mats["dk_trim"])
		_add_box(group, Vector3(col_x, 0.35, fz - 0.7), Vector3(0.85, 0.7, 0.85), mats["dk_trim"])
	_add_box(group, Vector3(cx, 9.6, fz - 0.7), Vector3(12.6, 1.2, 1.7), mats["dk_wall"])
	var sign := _add_box(group, Vector3(cx, 9.55, fz + 0.22), Vector3(12.2, 1.15, 0.18),
		ProceduralTextures.make_material("sign_dk", Color.WHITE, 0.55), PI, false)
	sign.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add_pediment(group, Vector3(cx, 10.05, fz - 0.7), 12.6, 2.5, 1.9, mats["dk_wall"])
	_add_box(group, Vector3(cx, 10.3, fz - 0.7), Vector3(12.9, 0.24, 2.0), mats["dk_wall"])
	# Wide entrance stairs and doors.
	for i in 4:
		_add_box(group, Vector3(cx, 0.14 + float(i) * 0.16, fz + 1.7 - float(i) * 0.55),
			Vector3(11.0 - float(i) * 0.7, 0.28, 1.1), mats["concrete"], 0.0, false)
	for dx in [-2.4, 0.0, 2.4]:
		_add_box(group, Vector3(cx + dx, 1.7, fz + 0.55), Vector3(1.7, 3.4, 0.18), mats["glass"], 0.0, false)
	# Facade windows: two upper rows on the centre, arched rows on wings.
	for row in 2:
		var wy := 5.4 + float(row) * 2.5
		for i in 6:
			var wx := cx - 3.75 + float(i) * 1.5
			var xf := Transform3D(Basis(), Vector3(wx, wy, fz + 0.62))
			if (i + row) % 4 == 0:
				lit_win.append(xf)
			else:
				dark_win.append(xf)
	for wx_v in [81.5, 94.5]:
		var wx: float = wx_v
		for i in 3:
			var x := wx - 1.6 + float(i) * 1.6
			dark_win.append(Transform3D(Basis().scaled(Vector3(1.0, 1.5, 1.0)), Vector3(x, 2.2, -5.42)))
			dark_win.append(Transform3D(Basis(), Vector3(x, 5.6, -5.42)))
	# Poster boards by the stairs, as in the photos.
	for px_v in [82.0, 94.0]:
		var px: float = px_v
		_add_box(group, Vector3(px, 1.15, -1.5), Vector3(1.7, 2.3, 0.16), mats["orange"], 0.0, false)
		physics.register_box(px, -1.5, 0.9, 0.3, 2.3)

# ---------------------------------------------------------------- plant

static func _build_plant_management(group: Node3D, physics: Node, mats: Dictionary, dark_win: Array[Transform3D], lit_win: Array[Transform3D]) -> void:
	# OSM: 222x31 m real, 9-12 levels -> long block south of the avenue,
	# east facade (with the УРАЛ sign) facing Predzavodskaya square.
	var bx := -85.0
	# Long lower wing and taller tower annex.
	_add_box(group, Vector3(bx, 5.5, 19.0), Vector3(6.4, 11.0, 30.0), mats["plant_wall"])
	_add_box(group, Vector3(bx, 10.0, 43.5), Vector3(7.0, 20.0, 19.0), mats["plant_wall"])
	_add_box(group, Vector3(-91.5, 4.0, 63.0), Vector3(6.0, 8.0, 18.0), mats["soviet"])
	physics.register_box(bx, 19.0, 3.3, 15.1, 11.0)
	physics.register_box(bx, 43.5, 3.6, 9.6, 20.0)
	physics.register_box(-91.5, 63.0, 3.1, 9.1, 8.0)
	# Grey roof slabs with the teal edge trim seen in current photos.
	_add_box(group, Vector3(bx, 11.15, 19.0), Vector3(6.8, 0.3, 30.4), mats["granite_dark"])
	_add_box(group, Vector3(bx, 20.15, 43.5), Vector3(7.4, 0.3, 19.4), mats["granite_dark"])
	for trim_x in [bx - 3.35, bx + 3.35]:
		_add_box(group, Vector3(trim_x, 11.05, 19.0), Vector3(0.28, 0.55, 30.4), mats["plant_trim"], 0.0, false)
	for trim_x in [bx - 3.65, bx + 3.65]:
		_add_box(group, Vector3(trim_x, 20.05, 43.5), Vector3(0.28, 0.55, 19.4), mats["plant_trim"], 0.0, false)
	# Roof sign on the east facade + emblems.
	var sign := _add_box(group, Vector3(bx + 3.45, 12.3, 19.0), Vector3(0.22, 1.7, 24.0),
		ProceduralTextures.make_material("sign_ural_plant", Color.WHITE, 0.5), PI, false)
	sign.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for ez in [5.2, 32.8]:
		var em := _add_cyl(group, Vector3(bx + 3.5, 12.3, ez), 0.85, 0.22, mats["orange"])
		em.rotation_degrees.z = 90.0
	# Window grid on the east facade (batched).
	var win_basis := Basis(Vector3.UP, PI * 0.5)
	for row in 4:
		var wy := 2.2 + float(row) * 2.45
		for i in 13:
			var wz := 6.5 + float(i) * 2.1
			var xf := Transform3D(win_basis, Vector3(bx + 3.28, wy, wz))
			if (i * 3 + row) % 6 == 0:
				lit_win.append(xf)
			else:
				dark_win.append(xf)
	for row in 7:
		var wy := 2.4 + float(row) * 2.5
		for i in 8:
			var wz := 36.0 + float(i) * 2.15
			var xf := Transform3D(win_basis, Vector3(bx + 3.58, wy, wz))
			if (i + row * 2) % 7 == 0:
				lit_win.append(xf)
			else:
				dark_win.append(xf)
	# Entrance canopy and doors facing the square.
	_add_box(group, Vector3(bx + 4.1, 3.1, 12.0), Vector3(2.2, 0.28, 6.4), mats["orange"])
	for dz in [-1.8, 0.0, 1.8]:
		_add_box(group, Vector3(bx + 3.28, 1.45, 12.0 + dz), Vector3(0.16, 2.9, 1.4), mats["glass"], 0.0, false)
	# Communications mast and orange flag on the tower.
	_add_cyl(group, Vector3(bx, 24.5, 43.5), 0.09, 8.0, mats["dark"])
	_add_box(group, Vector3(bx, 27.6, 43.5), Vector3(0.08, 0.08, 2.6), mats["dark"], 0.0, false)
	_add_cyl(group, Vector3(bx + 2.6, 22.2, 36.5), 0.06, 4.2, mats["dark"])
	_add_box(group, Vector3(bx + 2.6, 23.9, 37.35), Vector3(0.06, 0.85, 1.7), mats["orange"], 0.0, false)

static func _build_industrial(group: Node3D, physics: Node, effects: Node, mats: Dictionary) -> void:
	# Production halls behind the management building.
	for spec in [[-114.0, 30.0, 20.0, 24.0, 9.0], [-116.0, 62.0, 22.0, 26.0, 10.0], [-108.0, -22.0, 18.0, 20.0, 8.0]]:
		var hx: float = spec[0]
		var hz: float = spec[1]
		_add_box(group, Vector3(hx, float(spec[4]) * 0.5, hz), Vector3(float(spec[2]), float(spec[4]), float(spec[3])), mats["metal"])
		_add_box(group, Vector3(hx, float(spec[4]) + 0.25, hz), Vector3(float(spec[2]) + 0.5, 0.5, float(spec[3]) + 0.5), mats["granite_dark"])
		physics.register_box(hx, hz, float(spec[2]) * 0.5 + 0.1, float(spec[3]) * 0.5 + 0.1, float(spec[4]))
	for spec in [[-124.0, 44.0], [-102.0, 66.0]]:
		var ch_x: float = spec[0]
		var ch_z: float = spec[1]
		_add_cyl(group, Vector3(ch_x, 11.0, ch_z), 1.7, 22.0, mats["brick"])
		physics.register_box(ch_x, ch_z, 1.9, 1.9, 22.0)
		if effects != null:
			effects.add_smokestack(Vector3(ch_x, 22.3, ch_z))
	# Checkpoint arch over the plant drive.
	for pz_v in [12.2, 19.8]:
		var pz: float = pz_v
		_add_box(group, Vector3(-76.0, 2.6, pz), Vector3(1.1, 5.2, 1.1), mats["concrete"])
		physics.register_box(-76.0, pz, 0.65, 0.65, 5.2)
	_add_box(group, Vector3(-76.0, 5.6, 16.0), Vector3(1.2, 1.0, 9.4), mats["concrete"])
	var banner := _add_box(group, Vector3(-75.35, 5.6, 16.0), Vector3(0.16, 0.95, 8.6),
		ProceduralTextures.make_material("sign_ural", Color.WHITE, 0.55), PI, false)
	banner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Yard roads: drive from the prospekt loops through the plant territory.
	_add_box(group, Vector3(-100.0, 0.02, 14.5), Vector3(52.0, 0.06, 6.0), mats["asphalt"], 0.0, false)
	_add_box(group, Vector3(-100.0, 0.02, 45.5), Vector3(52.0, 0.06, 5.5), mats["asphalt"], 0.0, false)
	_add_box(group, Vector3(-120.0, 0.02, 30.0), Vector3(34.0, 0.06, 6.0), mats["asphalt"], PI * 0.5, false)
	# PO-2 ribbed concrete fence like the military base perimeter, with steel
	# gates where the yard road leaves to the plant drive.
	var mat_po2 := ProceduralTextures.make_material("po2_fence", Color.WHITE, 0.88, 0.02)
	var mat_rust := ProceduralTextures.make_material("corrugated_metal", Color(0.62, 0.42, 0.30), 0.7, 0.3)
	# North (z=11, x -128..-94), west (x=-128), south (z=74), east (x=-94, gate gap z 11..18)
	_po2_run(group, physics, mat_po2, mats, Vector2(-128.0, 11.0), Vector2(-94.0, 11.0))
	_po2_run(group, physics, mat_po2, mats, Vector2(-128.0, 11.0), Vector2(-128.0, 74.0))
	_po2_run(group, physics, mat_po2, mats, Vector2(-128.0, 74.0), Vector2(-94.0, 74.0))
	_po2_run(group, physics, mat_po2, mats, Vector2(-94.0, 18.0), Vector2(-94.0, 74.0))
	# Open steel gate leaves + posts at the yard entrance
	for gz in [11.0, 18.0]:
		_add_box(group, Vector3(-94.0, 1.7, gz), Vector3(0.55, 3.4, 0.55), mats["concrete"])
		physics.register_box(-94.0, gz, 0.4, 0.4, 3.4)
	var leaf_a := _add_box(group, Vector3(-96.4, 1.35, 9.2), Vector3(0.18, 2.7, 4.6), mat_rust, 0.65)
	var leaf_b := _add_box(group, Vector3(-96.4, 1.35, 19.8), Vector3(0.18, 2.7, 4.6), mat_rust, -0.65)
	leaf_a.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	leaf_b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

static func _po2_run(group: Node3D, physics: Node, mat_po2: Material, mats: Dictionary, a: Vector2, b: Vector2) -> void:
	var length := a.distance_to(b)
	var dir := (b - a) / length
	var yaw := atan2(-dir.y, dir.x)
	var spans := maxi(1, int(round(length / 4.5)))
	var span := length / float(spans)
	for i in spans:
		var c := a + dir * (float(i) + 0.5) * span
		_add_box(group, Vector3(c.x, 1.5, c.y), Vector3(span - 0.25, 3.0, 0.32), mat_po2, yaw)
		var post := a + dir * float(i) * span
		_add_box(group, Vector3(post.x, 1.62, post.y), Vector3(0.42, 3.25, 0.42), mats["concrete"], yaw)
	var mid := (a + b) * 0.5
	_add_box(group, Vector3(mid.x, 3.22, mid.y), Vector3(length, 0.35, 0.28), mats["dark"], yaw, false)
	if absf(dir.x) > 0.5:
		physics.register_box(mid.x, mid.y, length * 0.5, 0.5, 3.0)
	else:
		physics.register_box(mid.x, mid.y, 0.5, length * 0.5, 3.0)

# ---------------------------------------------------------------- ZiS

static func _build_zis_monument(group: Node3D, physics: Node, mats: Dictionary) -> void:
	# Predzavodskaya square memorial: ZiS-5V on a 2.5 m granite pedestal,
	# two 16.5 m stelae ("open factory gates") joined by a truss behind it.
	var cx := -59.0
	var cz := -9.0
	# Stepped approach from the avenue.
	for i in 3:
		_add_box(group, Vector3(cx + 7.5 - float(i) * 1.1, 0.12 + float(i) * 0.14, cz),
			Vector3(2.2, 0.24, 11.0 - float(i) * 1.4), mats["concrete"], 0.0, false)
	# Pedestal with the date plaque.
	_add_box(group, Vector3(cx, 1.05, cz), Vector3(9.6, 2.1, 4.6), mats["granite"])
	_add_box(group, Vector3(cx, 2.22, cz), Vector3(10.0, 0.26, 5.0), mats["granite_dark"])
	var plaque := _add_box(group, Vector3(cx, 1.15, cz + 2.42), Vector3(6.8, 1.05, 0.16),
		ProceduralTextures.make_material("sign_zis_1944", Color.WHITE, 0.5), PI, false)
	plaque.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics.register_box(cx, cz, 5.0, 2.5, 2.4)
	# The truck itself, nose to the east (toward the avenue approach).
	var truck := Node3D.new()
	truck.name = "ZiS5VMonument"
	truck.position = Vector3(cx, 2.35, cz)
	group.add_child(truck)
	# Flatbed with side boards.
	_add_box(truck, Vector3(-2.5, 1.25, 0.0), Vector3(4.4, 0.22, 2.3), mats["zis_green"])
	for sz in [-1.12, 1.12]:
		_add_box(truck, Vector3(-2.5, 1.72, sz), Vector3(4.4, 0.78, 0.12), mats["zis_green"])
	_add_box(truck, Vector3(-4.68, 1.72, 0.0), Vector3(0.12, 0.78, 2.3), mats["zis_green"])
	# Cab (wooden wartime cab: boxy, small windows) and long hood.
	_add_box(truck, Vector3(0.15, 1.85, 0.0), Vector3(1.7, 1.85, 2.15), mats["zis_green"])
	_add_box(truck, Vector3(0.15, 2.85, 0.0), Vector3(1.8, 0.16, 2.25), mats["granite_dark"])
	_add_box(truck, Vector3(1.02, 2.25, 0.0), Vector3(0.14, 0.85, 1.75), mats["glass"], 0.0, false)
	for sz in [-1.09, 1.09]:
		_add_box(truck, Vector3(0.25, 2.3, sz), Vector3(1.05, 0.72, 0.1), mats["glass"], 0.0, false)
	_add_box(truck, Vector3(2.35, 1.55, 0.0), Vector3(2.6, 1.05, 1.85), mats["zis_green"])
	_add_box(truck, Vector3(3.72, 1.45, 0.0), Vector3(0.22, 1.25, 1.7), mats["dark"])
	for sz in [-0.62, 0.62]:
		var lamp := _add_cyl(truck, Vector3(3.86, 1.78, sz), 0.21, 0.22, mats["white"])
		lamp.rotation_degrees.z = 90.0
	# Fenders, running boards, wheels.
	for wx in [2.55, -2.9]:
		for sz in [-1.08, 1.08]:
			var wheel := _add_cyl(truck, Vector3(wx, 0.62, sz), 0.62, 0.42, mats["dark"])
			wheel.rotation_degrees.x = 90.0
			var hub := _add_cyl(truck, Vector3(wx, 0.62, sz + signf(sz) * 0.22), 0.26, 0.08, mats["zis_green"])
			hub.rotation_degrees.x = 90.0
	for sz in [-1.05, 1.05]:
		_add_box(truck, Vector3(2.55, 1.32, sz), Vector3(1.9, 0.16, 0.55), mats["zis_green"])
		_add_box(truck, Vector3(0.7, 0.95, sz), Vector3(1.9, 0.14, 0.5), mats["dark"])
	# Twin stelae and truss behind the truck.
	for sz_v in [-5.2, 5.2]:
		var sz: float = sz_v
		var stela := _add_box(group, Vector3(cx - 6.4, 6.0, cz + sz), Vector3(1.3, 12.0, 2.3), mats["concrete"])
		stela.rotation_degrees.x = -signf(sz) * 2.5
		physics.register_box(cx - 6.4, cz + sz, 0.8, 1.3, 12.0)
	_add_box(group, Vector3(cx - 6.4, 10.6, cz), Vector3(0.55, 0.55, 11.6), mats["metal"])
	_add_box(group, Vector3(cx - 6.4, 9.4, cz), Vector3(0.35, 0.35, 11.6), mats["metal"])
	for i in 7:
		var brace := _add_box(group, Vector3(cx - 6.4, 10.0, cz - 4.8 + float(i) * 1.6), Vector3(0.22, 1.5, 0.22), mats["metal"], 0.0, false)
		brace.rotation_degrees.x = 38.0 if i % 2 == 0 else -38.0
	# Semicircle of history panels east of the monument.
	var panel_cols := [Color(0.25, 0.42, 0.25), Color(0.20, 0.32, 0.52), Color(0.45, 0.30, 0.18),
		Color(0.30, 0.30, 0.34), Color(0.52, 0.22, 0.16), Color(0.24, 0.40, 0.44), Color(0.55, 0.42, 0.20)]
	for i in 7:
		var ang := deg_to_rad(-66.0 + float(i) * 22.0)
		var px := cx + cos(ang) * 11.5
		var pz := cz + sin(ang) * 11.5
		var panel := _add_box(group, Vector3(px, 1.35, pz), Vector3(0.35, 2.7, 1.7), mats["concrete"], -ang, false)
		var face := _add_box(group, Vector3(px, 1.45, pz), Vector3(0.42, 2.1, 1.35), _mat(panel_cols[i], 0.6), -ang, false)
		panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		physics.register_box(px, pz, 0.7, 0.7, 2.7)

# ---------------------------------------------------------------- housing

static func _build_residential(group: Node3D, voxel_sys: Node, effects: Node, mats: Dictionary, physics: Node = null) -> int:
	var palette := [
		Color(0.92, 0.85, 0.74), Color(0.88, 0.64, 0.50), Color(0.96, 0.85, 0.64),
		Color(0.78, 0.80, 0.84), Color(0.90, 0.74, 0.64), Color(0.84, 0.77, 0.68),
	]
	var balcony_xf: Array[Transform3D] = []
	var reveal_xf: Array[Transform3D] = []
	var dark_xf: Array[Transform3D] = []
	var lit_xf: Array[Transform3D] = []
	var fire_xf: Array[Transform3D] = []
	var roof_xf: Array[Transform3D] = []
	var vent_xf: Array[Transform3D] = []
	var pipe_xf: Array[Transform3D] = []
	var overlay_map: Dictionary = {}
	var built := 0

	for bi in REAL_BUILDINGS.size():
		var spec: Array = REAL_BUILDINGS[bi]
		var centre := real_to_game(float(spec[0]), float(spec[1]))
		var bw := clampf(float(spec[2]) * 0.24, 7.0, 24.0)
		var bd := clampf(float(spec[3]) * 0.30, 4.6, 13.0)
		var floors := int(spec[5])
		var bh := float(floors) * 2.7
		# Real long-axis direction mapped into game space.
		var ang := deg_to_rad(float(spec[4]))
		var dir := Vector2(-sin(ang), -cos(ang))
		var yaw := atan2(-dir.y, dir.x)
		# Keep the prospekt corridor and landmark plots clear.
		var ez := absf(sin(yaw)) * bw * 0.5 + absf(cos(yaw)) * bd * 0.5
		if centre.x > -148.0 and centre.x < 142.0 and centre.y - ez < 8.6 and centre.y + ez > -8.6:
			centre.y = (8.6 + ez) if centre.y >= 0.0 else -(8.6 + ez)
		if _inside_rect(centre, 72.0, 104.0, -28.0, 6.0) or _inside_rect(centre, -74.0, -40.0, -24.0, 10.0) \
				or _inside_rect(centre, -96.0, -76.0, -2.0, 58.0):
			continue
		var col: Color = palette[bi % palette.size()]
		var has_fire := bi % 9 == 4
		var b_id: int = bi
		built += 1
		# Modelled Stalin-era block like the DK district sketch:
		# beige body, cornice, grey pitched roof, chimneys.
		var body_mat := StandardMaterial3D.new()
		body_mat.albedo_texture = ProceduralTextures.get_texture(PanelkiGenerator.facade_variant(bi + 1))
		body_mat.albedo_color = col
		body_mat.roughness = 0.88
		body_mat.uv1_scale = Vector3(bw / 13.6, bh / 10.8, 1.0)
		if voxel_sys != null:
			voxel_sys.register_building(centre.x, centre.y, bw, bh, bd, col, yaw)
		else:
			_add_box(group, Vector3(centre.x, bh * 0.5, centre.y), Vector3(bw, bh, bd), body_mat, yaw)
		_add_box(group, Vector3(centre.x, bh + 0.18, centre.y), Vector3(bw + 0.5, 0.36, bd + 0.5), _mat(Color(0.94, 0.90, 0.82), 0.85), yaw)
		var roof := MeshInstance3D.new()
		var prism := PrismMesh.new()
		prism.size = Vector3(bw + 0.4, 1.7, bd + 0.4)
		roof.mesh = prism
		var roof_mat := StandardMaterial3D.new()
		roof_mat.albedo_texture = load("res://textures/roof_shingles.jpg")
		roof_mat.uv1_scale = Vector3(bw / 6.0, 2.0, 1.0)
		roof_mat.roughness = 0.92
		roof.material_override = roof_mat
		roof.position = Vector3(centre.x, bh + 1.15, centre.y)
		roof.rotation.y = yaw
		roof.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		group.add_child(roof)
		if physics != null:
			physics.register_box(centre.x, centre.y, bw * 0.5, bd * 0.5, bh)
		# Panelki dressing: glazed balconies, entrances, shop signs facing
		# the prospekt (local side whose world z points back to z=0).
		var street_side := -signf(centre.y) * signf(cos(yaw))
		if street_side == 0.0:
			street_side = 1.0
		PanelkiGenerator.decorate(centre, bw, bd, floors, yaw, bi + 1, street_side, false)
		var b_bal := []
		var b_reveal := []
		var b_dark := []
		var b_lit := []
		var b_fire := []
		var basis := Basis(Vector3.UP, yaw)
		var cols := PanelkiGenerator.grid_cols(bw)
		var ent_cols := PanelkiGenerator.entrance_cols(bw)
		var shp_cols := PanelkiGenerator.shop_cols(bw)
		var door_side := -street_side
		for fl in floors:
			var wy := PanelkiGenerator.window_y(fl)
			for ci in cols:
				var lx := PanelkiGenerator.bay_x(bw, ci)
				for side_v in [-1.0, 1.0]:
					var side: float = side_v
					var wp := _local(centre, yaw, lx, bd * 0.5 * side + 0.10 * side)
					var xf := Transform3D(Basis(Vector3.UP, yaw if side > 0.0 else yaw + PI), Vector3(wp.x, wy, wp.y))
					if fl == 0 and ((side == door_side and ent_cols.has(ci)) or (side == street_side and PanelkiGenerator.has_shop(bw, floors, bi + 1) and shp_cols.has(ci))):
						continue
					# Dark reveal socket behind the glass (recessed window).
					var rp2 := _local(centre, yaw, lx, bd * 0.5 * side + 0.04 * side)
					reveal_xf.append(Transform3D(basis, Vector3(rp2.x, wy, rp2.y)))
					b_reveal.append(reveal_xf.size() - 1)
					var roll := (bi * 7 + fl * 5 + ci * 3 + int(side + 2)) % 11
					if has_fire and fl == floors - 2 and ci == 1 and side > 0.0:
						fire_xf.append(xf)
						b_fire.append(fire_xf.size() - 1)
						if effects != null:
							var fp := _local(centre, yaw, lx, bd * 0.5 + 0.45)
							effects.add_ambient_fire(Vector3(fp.x, wy, fp.y), 0.9)
					elif roll <= 2:
						lit_xf.append(xf)
						b_lit.append(lit_xf.size() - 1)
					else:
						dark_xf.append(xf)
						b_dark.append(dark_xf.size() - 1)
					if fl > 0 and (ci + bi + 1) % 3 == 0:
						var bp := _local(centre, yaw, lx, bd * 0.5 * side + 0.52 * side)
						balcony_xf.append(Transform3D(basis, Vector3(bp.x, wy - 0.8, bp.y)))
						b_bal.append(balcony_xf.size() - 1)
		overlay_map[b_id] = {"bal": b_bal, "dark": b_dark, "lit": b_lit, "fire": b_fire, "reveal": b_reveal}
		var rp := _local(centre, yaw, -bw * 0.28 if bi % 2 == 0 else bw * 0.28, -bd * 0.18)
		roof_xf.append(Transform3D(basis, Vector3(rp.x, bh + 0.5, rp.y)))
		# Roof vents + downpipes (AC/entrances: PanelkiGenerator, on-grid).
		var vp := _local(centre, yaw, bw * 0.3, bd * 0.2)
		vent_xf.append(Transform3D(basis, Vector3(vp.x, bh + 2.2, vp.y)))
		var pp := _local(centre, yaw, bw * 0.5 + 0.15, bd * 0.5 + 0.15)
		pipe_xf.append(Transform3D(basis, Vector3(pp.x, bh * 0.5, pp.y)))

	var mm_bal := _make_mm(Vector3(2.0, 0.9, 0.85), _mat(Color(0.38, 0.36, 0.34), 0.95), balcony_xf, group)
	var mm_reveal := _make_mm(Vector3(1.52, 1.72, 0.06), _mat(Color(0.16, 0.15, 0.14), 0.95), reveal_xf, group)
	var mat_w_dark := ProceduralTextures.make_material("win_dark_tex", Color.WHITE, 0.3)
	var mm_dark := _make_mm_quad(Vector2(1.3, 1.5), mat_w_dark, dark_xf, group)
	var mat_w_lit := ProceduralTextures.make_material("win_lit_tex", Color.WHITE, 0.45)
	mat_w_lit.emission_enabled = true
	mat_w_lit.emission = Color(1.0, 0.82, 0.50)
	mat_w_lit.emission_texture = ProceduralTextures.get_texture("win_lit_tex")
	mat_w_lit.emission_energy_multiplier = 0.55
	var mm_lit := _make_mm_quad(Vector2(1.3, 1.5), mat_w_lit, lit_xf, group)
	var mat_w_fire := StandardMaterial3D.new()
	mat_w_fire.albedo_color = Color(1.0, 0.44, 0.10)
	mat_w_fire.emission_enabled = true
	mat_w_fire.emission = Color(1.0, 0.36, 0.06)
	mat_w_fire.emission_energy_multiplier = 2.8
	var mm_fire := _make_mm(Vector3(1.35, 1.45, 0.15), mat_w_fire, fire_xf, group)
	_make_mm(Vector3(3.2, 1.0, 2.6), mats["concrete"], roof_xf, group)
	_make_mm(Vector3(0.55, 1.1, 0.55), _mat(Color(0.55, 0.57, 0.58), 0.75), vent_xf, group)
	_make_mm(Vector3(0.16, 9.0, 0.16), _mat(Color(0.45, 0.38, 0.32), 0.85), pipe_xf, group)
	if voxel_sys != null:
		voxel_sys.bind_overlay_meshes(mm_bal, mm_dark, mm_lit, mm_fire, overlay_map, mm_reveal)
		voxel_sys.finalize_mesh()
	return built

static func _place_shops(group: Node3D, physics: Node) -> void:
	if not ResourceLoader.exists("res://models/external/little_shop.glb"):
		return
	for spot in [Vector3(34.0, 0.0, 14.5), Vector3(-28.0, 0.0, 14.5), Vector3(58.0, 0.0, -14.5)]:
		var shop := ExternalAssetLoader.instantiate_normalized("res://models/external/little_shop.glb", 10.0, "max_xz", false, 180.0 if spot.z < 0.0 else 0.0)
		if shop != null:
			shop.position = spot
			group.add_child(shop)
			physics.register_box(spot.x, spot.z, 4.8, 3.8, 4.0)

static func _build_street_furniture(group: Node3D, foliage: Node, mats: Dictionary) -> void:
	# Lamp posts along the prospekt (two batched draw calls).
	var pole_xf: Array[Transform3D] = []
	var head_xf: Array[Transform3D] = []
	var head_off_xf: Array[Transform3D] = []
	for i in 21:
		var lx := -140.0 + float(i) * 14.0
		for sz in [-7.4, 7.4]:
			pole_xf.append(Transform3D(Basis(), Vector3(lx, 2.6, sz)))
			# Some lamps work, some are dead.
			if (i * 7 + int(sz)) % 3 == 0:
				head_off_xf.append(Transform3D(Basis(), Vector3(lx, 5.3, sz - signf(sz) * 0.7)))
			else:
				head_xf.append(Transform3D(Basis(), Vector3(lx, 5.3, sz - signf(sz) * 0.7)))
	_make_mm(Vector3(0.16, 5.2, 0.16), mats["dark"], pole_xf, group)
	var mat_lamp := StandardMaterial3D.new()
	mat_lamp.albedo_color = Color(1.0, 0.92, 0.74)
	mat_lamp.emission_enabled = true
	mat_lamp.emission = Color(1.0, 0.88, 0.64)
	mat_lamp.emission_energy_multiplier = 1.8
	_make_mm(Vector3(0.55, 0.22, 1.5), mat_lamp, head_xf, group)
	_make_mm(Vector3(0.55, 0.22, 1.5), _mat(Color(0.22, 0.23, 0.24), 0.9), head_off_xf, group)
	if foliage == null:
		return
	# Predzavodskaya square and DK skver planting.
	for i in 16:
		var a := float(i) / 16.0 * TAU
		foliage.add_tree(Vector3(-57.0 + cos(a) * 12.5, 0.0, -9.0 + sin(a) * 11.0), i % 3)
	for i in 18:
		var tx := 76.0 + float(i % 6) * 4.8
		var tz := -49.0 + float(i / 6) * 10.0
		if absf(tx - 88.0) < 3.0:
			continue
		foliage.add_tree(Vector3(tx, 0.0, tz), (i + 1) % 3)
	# Avenue rows and courtyard trees.
	for i in 24:
		var tx := -136.0 + float(i) * 11.5
		if absf(tx + 57.0) > 16.0 and absf(tx - 88.0) > 17.0:
			foliage.add_tree(Vector3(tx, 0.0, -10.5), i % 3)
		if i % 2 == 0 and absf(tx + 85.0) > 10.0:
			foliage.add_tree(Vector3(tx + 5.0, 0.0, 10.5), (i + 2) % 3)
	for i in 20:
		var tx := -120.0 + float(i) * 12.0
		var tz := -34.0 if i % 2 == 0 else 38.0
		foliage.add_tree(Vector3(tx, 0.0, tz), i % 3)

# ---------------------------------------------------------------- helpers

static func _inside_rect(p: Vector2, min_x: float, max_x: float, min_z: float, max_z: float) -> bool:
	return p.x > min_x and p.x < max_x and p.y > min_z and p.y < max_z

static func _local(centre: Vector2, yaw: float, lx: float, lz: float) -> Vector2:
	return Vector2(centre.x + cos(yaw) * lx + sin(yaw) * lz,
		centre.y - sin(yaw) * lx + cos(yaw) * lz)

static func _mat(col: Color, roughness: float = 0.82, metallic: float = 0.04) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = roughness
	m.metallic = metallic
	return m

static func _add_box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material, yaw: float = 0.0, shadow: bool = true) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation.y = yaw
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 340.0
	parent.add_child(mi)
	return mi

static func _add_cyl(parent: Node3D, pos: Vector3, radius: float, height: float, mat: Material) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 14
	var mi := MeshInstance3D.new()
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mi.visibility_range_end = 340.0
	parent.add_child(mi)
	return mi

static func _add_pediment(parent: Node3D, pos: Vector3, w: float, h: float, d: float, mat: Material) -> MeshInstance3D:
	var hw := w * 0.5
	var hd := d * 0.5
	var a := Vector3(-hw, 0.0, hd)
	var b := Vector3(hw, 0.0, hd)
	var c := Vector3(0.0, h, hd)
	var a2 := Vector3(-hw, 0.0, -hd)
	var b2 := Vector3(hw, 0.0, -hd)
	var c2 := Vector3(0.0, h, -hd)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_tri(st, a, b, c)
	_tri(st, b2, a2, c2)
	_quad(st, a, a2, b2, b)
	_quad(st, b, b2, c2, c)
	_quad(st, c, c2, a2, a)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi

static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	st.set_uv(Vector2(a.x * 0.15, a.y * 0.15))
	st.add_vertex(a)
	st.set_uv(Vector2(b.x * 0.15, b.y * 0.15))
	st.add_vertex(b)
	st.set_uv(Vector2(c.x * 0.15, c.y * 0.15))
	st.add_vertex(c)

static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	_tri(st, a, b, c)
	_tri(st, a, c, d)

static func _make_mm_quad(size: Vector2, mat: Material, xforms: Array[Transform3D], parent: Node3D) -> MultiMeshInstance3D:
	var qm := QuadMesh.new()
	qm.size = size
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = qm
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.custom_aabb = AABB(Vector3(-170.0, -2.0, -130.0), Vector3(340.0, 40.0, 260.0))
	parent.add_child(mmi)
	return mmi

static func _make_mm(size: Vector3, mat: Material, xforms: Array[Transform3D], parent: Node3D) -> MultiMeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = bm
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.custom_aabb = AABB(Vector3(-170.0, -2.0, -130.0), Vector3(340.0, 40.0, 260.0))
	parent.add_child(mmi)
	return mmi


static func _build_dk_square(group: Node3D, mats: Dictionary) -> void:
	# Sketch-accurate DK square: fountain, flowerbeds, tram tracks,
	# bus stops, crosswalks, paving.
	var pave := _mat(Color(0.62, 0.60, 0.56), 0.95)
	_add_box(group, Vector3(88, 0.06, 14), Vector3(52, 0.12, 22), pave, 0, false)
	# fountain
	var basin := MeshInstance3D.new()
	var bc := CylinderMesh.new()
	bc.top_radius = 3.4
	bc.bottom_radius = 3.7
	bc.height = 0.7
	basin.mesh = bc
	basin.material_override = _mat(Color(0.55, 0.57, 0.58), 0.8)
	basin.position = Vector3(88, 0.35, 12)
	group.add_child(basin)
	var water := MeshInstance3D.new()
	var wc := CylinderMesh.new()
	wc.top_radius = 3.1
	wc.bottom_radius = 3.1
	wc.height = 0.15
	water.mesh = wc
	var wm := _mat(Color(0.25, 0.55, 0.70), 0.25)
	wm.metallic = 0.4
	water.material_override = wm
	water.position = Vector3(88, 0.72, 12)
	group.add_child(water)
	var jet := MeshInstance3D.new()
	var jc := CylinderMesh.new()
	jc.top_radius = 0.12
	jc.bottom_radius = 0.55
	jc.height = 2.6
	jet.mesh = jc
	jet.material_override = wm
	jet.position = Vector3(88, 2.0, 12)
	group.add_child(jet)
	# flowerbeds with spruces
	for fx in [74.0, 102.0]:
		_add_box(group, Vector3(fx, 0.22, 12), Vector3(9, 0.45, 5), _mat(Color(0.24, 0.38, 0.20), 0.95), 0, false)
		for tx in [-3.0, 0.0, 3.0]:
			var spruce := MeshInstance3D.new()
			var cone := CylinderMesh.new()
			cone.top_radius = 0.15
			cone.bottom_radius = 1.1
			cone.height = 3.6
			cone.radial_segments = 8
			spruce.mesh = cone
			spruce.material_override = _mat(Color(0.14, 0.30, 0.18), 0.95)
			spruce.position = Vector3(fx + tx, 2.1, 12)
			group.add_child(spruce)
	# tram tracks along the prospekt
	var rail_mat := _mat(Color(0.55, 0.57, 0.60), 0.35, 0.8)
	for rz in [-2.2, -0.8, 0.8, 2.2]:
		_add_box(group, Vector3(0, 0.09, rz), Vector3(290, 0.05, 0.14), rail_mat, 0, false)
	for sx in range(-140, 145, 4):
		_add_box(group, Vector3(float(sx), 0.07, 0), Vector3(0.5, 0.04, 5.4), _mat(Color(0.30, 0.26, 0.22), 0.95), 0, false)
	# bus stops: shelter + sign
	for stop_x in [-60.0, 30.0, 96.0]:
		for side_v in [-1.0, 1.0]:
			var side: float = side_v
			_add_box(group, Vector3(stop_x, 2.45, side * 10.6), Vector3(5.2, 0.12, 1.7), _mat(Color(0.35, 0.38, 0.40), 0.7), 0, false)
			for px in [-2.3, 2.3]:
				_add_box(group, Vector3(stop_x + px, 1.2, side * 11.2), Vector3(0.12, 2.4, 0.12), rail_mat, 0, false)
			_add_box(group, Vector3(stop_x, 0.55, side * 11.0), Vector3(4.4, 0.1, 0.5), _mat(Color(0.45, 0.32, 0.20), 0.9), 0, false)
	# red-white plant chimneys like the reference
	for ch in [[-118.0, 58.0, 34.0], [-110.0, 62.0, 38.0], [-103.0, 56.0, 26.0]]:
		for seg in 6:
			var segm := MeshInstance3D.new()
			var cyl := CylinderMesh.new()
			cyl.top_radius = 1.5 - float(seg) * 0.12
			cyl.bottom_radius = 1.62 - float(seg) * 0.12
			cyl.height = float(ch[2]) / 6.0
			segm.mesh = cyl
			segm.material_override = _mat(Color(0.85, 0.25, 0.18) if seg % 2 == 0 else Color(0.92, 0.92, 0.90), 0.85)
			segm.position = Vector3(float(ch[0]), float(ch[2]) / 12.0 + float(seg) * float(ch[2]) / 6.0, float(ch[1]))
			group.add_child(segm)
	# modern white residential blocks north of prospekt
	for mb in [[-30.0, -52.0], [6.0, -56.0], [44.0, -54.0]]:
		_add_box(group, Vector3(mb[0], 11, mb[1]), Vector3(30, 22, 13), _mat(Color(0.90, 0.90, 0.88), 0.8))
		_add_box(group, Vector3(mb[0], 22.4, mb[1]), Vector3(30.6, 0.8, 13.6), _mat(Color(0.45, 0.46, 0.48), 0.9))
		for wx in range(-12, 14, 4):
			for wy in range(3, 21, 3):
				_add_box(group, Vector3(mb[0] + float(wx), float(wy), mb[1] + 6.56), Vector3(2.2, 1.8, 0.12), _mat(Color(0.16, 0.22, 0.28), 0.3), 0, false)
	# bollards + trash bins along prospekt
	for bx in range(-120, 125, 12):
		for side_v in [-1.0, 1.0]:
			_add_box(group, Vector3(float(bx), 0.4, side_v * 9.4), Vector3(0.28, 0.8, 0.28), _mat(Color(0.35, 0.36, 0.38), 0.8), 0, false)
	# crosswalks near DK
	var cw_mat := _mat(Color(0.92, 0.92, 0.88), 0.9)
	for cx in [64.0, 112.0]:
		for i in 7:
			_add_box(group, Vector3(cx, 0.08, -7.5 + float(i) * 2.5), Vector3(3.2, 0.04, 1.1), cw_mat, 0, false)

static func _build_courtyards_garages(group: Node3D, physics: Node, mats: Dictionary) -> void:
	# Russian courtyards: garage rows, playgrounds behind the blocks.
	var garage_xf: Array[Transform3D] = []
	for row_z in [-42.0, 42.0, -68.0, 68.0]:
		for i in 14:
			var gx := -120.0 + float(i) * 17.0
			if absf(gx - 88.0) < 20.0:
				continue
			garage_xf.append(Transform3D(Basis(), Vector3(gx, 1.25, row_z)))
			if physics != null:
				physics.register_box(gx, row_z, 2.6, 1.8, 2.5)
	_make_mm(Vector3(5.2, 2.5, 3.6), mats["metal"], garage_xf, group)
	# Playground frames in courtyards.
	for spot in [Vector3(-60, 0, 30), Vector3(0, 0, -30), Vector3(60, 0, 30), Vector3(-100, 0, -30)]:
		_add_box(group, spot + Vector3(0, 1.1, 0), Vector3(4.5, 0.15, 0.15), mats["orange"], 0.0)
		_add_box(group, spot + Vector3(-2.1, 0.55, 0), Vector3(0.15, 1.1, 0.15), mats["dark"], 0.0)
		_add_box(group, spot + Vector3(2.1, 0.55, 0), Vector3(0.15, 1.1, 0.15), mats["dark"], 0.0)

static func _build_river_bridge(group: Node3D, physics: Node, mats: Dictionary) -> void:
	# Miass river east of the district, road continues over a bridge.
	var water := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(46.0, 380.0)
	water.mesh = plane
	var sh := Shader.new()
	sh.code = "shader_type spatial; render_mode blend_mix, depth_prepass_alpha; void fragment(){ float w = sin(UV.x*90.0 + TIME*1.6)*0.5 + sin(UV.y*160.0 - TIME*2.2)*0.5; ALBEDO = mix(vec3(0.05,0.16,0.22), vec3(0.16,0.34,0.42), w*0.5+0.5); ALPHA = 0.88; ROUGHNESS = 0.15; SPECULAR = 0.7; }"
	var sm := ShaderMaterial.new()
	sm.shader = sh
	water.material_override = sm
	water.position = Vector3(178.0, -0.6, 0.0)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	group.add_child(water)
	# Banks.
	_add_box(group, Vector3(153.0, -0.2, 0), Vector3(6.0, 0.8, 380.0), mats["grass"], 0.0)
	_add_box(group, Vector3(203.0, -0.2, 0), Vector3(6.0, 0.8, 380.0), mats["grass"], 0.0)
	# Bridge deck + rails + piers, prospekt continues east.
	_add_box(group, Vector3(178.0, 0.18, 0), Vector3(56.0, 0.36, 13.0), mats["asphalt"], 0.0)
	for rz in [-6.2, 6.2]:
		_add_box(group, Vector3(178.0, 0.85, rz), Vector3(56.0, 0.9, 0.25), mats["metal"], 0.0)
	for px in [162.0, 178.0, 194.0]:
		_add_box(group, Vector3(px, 0.2, 0), Vector3(2.4, 2.4, 10.0), mats["concrete"], 0.0)

static func _build_east_district(group: Node3D, physics: Node, mats: Dictionary) -> void:
	# East bank of Miass (GIS-inspired): administration (merya) + city hospital.
	_add_box(group, Vector3(280.0, 0.05, 0), Vector3(170.0, 0.1, 220.0), mats["grass"], 0.0)
	_add_box(group, Vector3(280.0, 0.12, 0), Vector3(170.0, 0.12, 13.0), mats["asphalt"], 0.0)
	# Mayor office: columns + flag + square.
	_add_box(group, Vector3(260.0, 6.0, -38.0), Vector3(44.0, 12.0, 16.0), mats["concrete"], 0.0)
	for i in 8:
		_add_box(group, Vector3(242.0 + i * 5.2, 5.0, -28.5), Vector3(1.1, 10.0, 1.1), mats["concrete"], 0.0)
	_add_box(group, Vector3(260.0, 12.6, -38.0), Vector3(46.0, 1.2, 18.0), mats["metal"], 0.0)
	_add_box(group, Vector3(260.0, 0.15, -20.0), Vector3(50.0, 0.15, 16.0), mats["asphalt"], 0.0)
	if physics != null: physics.register_box(260.0, -38.0, 44.0, 16.0, 12.0)
	# City hospital: white block with generated hospital facade, red cross sign.
	var hosp_mat := StandardMaterial3D.new()
	hosp_mat.albedo_texture = load("res://textures/hospital_facade.png")
	hosp_mat.uv1_triplanar = true
	hosp_mat.uv1_world_triplanar = true
	hosp_mat.uv1_scale = Vector3(0.08, 0.08, 0.08)
	hosp_mat.roughness = 0.85
	_add_box(group, Vector3(300.0, 7.5, 42.0), Vector3(52.0, 15.0, 18.0), hosp_mat, 0.0)
	_add_box(group, Vector3(300.0, 15.6, 42.0), Vector3(54.0, 1.2, 20.0), mats["metal"], 0.0)
	if physics != null: physics.register_box(300.0, 42.0, 52.0, 18.0, 15.0)
	# Barricades with 7m passage + supply crates/barrels.
	for bp in [Vector3(220,0,-8), Vector3(280,0,10), Vector3(340,0,-8)]:
		_add_box(group, bp + Vector3(0,0.8,-6), Vector3(2.0,1.6,8.0), mats["concrete"], 0.0)
		_add_box(group, bp + Vector3(0,0.8,6), Vector3(2.0,1.6,8.0), mats["concrete"], 0.0)
	for sp in [Vector3(260,0,-20), Vector3(300,0,28)]:
		_add_box(group, sp + Vector3(4,0.6,0), Vector3(2.4,1.2,1.6), mats["concrete"], 0.0)
		_add_box(group, sp + Vector3(-4,0.6,2), Vector3(1.2,1.2,1.2), mats["concrete"], 0.0)
	# Real GIS buildings/roads (OSM export, mayor office origin).
	# Buildings split by footprint/floors into 3 MultiMeshes so the generated
	# RESTAND textures all get used; world triplanar keeps window size in
	# metres regardless of each building's scale (plain uv1_scale cropped
	# one corner of the texture across the whole facade).
	var buckets := {"residential": [], "commercial": [], "industrial": []}
	for b in MiassGisData.BUILDINGS:
		var area := float(b[2]) * float(b[3])
		var floors := int(b[4])
		# GeoJSON archetype classification (tags absent in the baked
		# data, so footprint/floors decide); buckets stay the same.
		var arch := UralLandscapeBuilder.classify(area, floors)
		var kind := "residential"
		if arch == "industrial" or arch == "mall" or arch == "gas_station":
			kind = "industrial"
		elif arch == "shop":
			kind = "commercial"
		buckets[kind].append(b)
	# Panelki dressing + windows for near residential GIS blocks.
	var east_seed := 0
	for b in buckets["residential"]:
		east_seed += 1
		if absf(float(b[1])) > 170.0 or float(b[0]) < 185.0 or float(b[0]) > 390.0 or int(b[4]) < 4 or maxf(float(b[2]), float(b[3])) < 11.0 or minf(float(b[2]), float(b[3])) < 4.5:
			continue
		var bw2 := float(b[2])
		var bd2 := float(b[3])
		var yaw2 := 0.0
		if bd2 > bw2:
			var tmp := bw2; bw2 = bd2; bd2 = tmp; yaw2 = PI * 0.5
		PanelkiGenerator.decorate(Vector2(float(b[0]), float(b[1])), bw2, bd2,
			int(b[4]), yaw2, 1000 + east_seed, 1.0, true)
	# Split residential into 3 facade finishes by seed so the east
	# bank is not one cloned texture (+2 draw calls, still batched).
	var res_all: Array = buckets["residential"]
	buckets.erase("residential")
	for vi in 3:
		buckets["residential_%d" % vi] = []
	for ri in res_all.size():
		buckets["residential_%d" % (ri % 3)].append(res_all[ri])
	var gis_tex := {
		"residential_0": ["panel_facade", 0.0735],
		"residential_1": ["panel_facade_beige", 0.0735],
		"residential_2": ["panel_facade_green", 0.0735],
		"commercial": ["res://textures/commercial_glass.png", 0.10],
		"industrial": ["res://textures/industrial_wall.png", 0.06],
	}
	for kind in buckets:
		var list: Array = buckets[kind]
		if list.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		var unit := BoxMesh.new(); unit.size = Vector3.ONE; mm.mesh = unit
		mm.instance_count = list.size()
		for i in list.size():
			var b: Array = list[i]
			var h := float(b[4]) * 3.0
			mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(float(b[2]), h, float(b[3]))), Vector3(float(b[0]), h * 0.5, float(b[1]))))
		var mmi := MultiMeshInstance3D.new(); mmi.multimesh = mm
		var gis_mat := StandardMaterial3D.new()
		gis_mat.albedo_texture = ProceduralTextures.get_texture(gis_tex[kind][0]) if kind.begins_with("residential") else load(gis_tex[kind][0])
		if kind.begins_with("residential"):
			gis_mat.albedo_color = Color(0.82, 0.78, 0.72)
		gis_mat.uv1_triplanar = true
		gis_mat.uv1_world_triplanar = true
		var s := float(gis_tex[kind][1])
		gis_mat.uv1_scale = Vector3(s, s * 13.6 / 10.8, s) if kind.begins_with("residential") else Vector3(s, s, s)
		gis_mat.roughness = 0.85
		mmi.material_override = gis_mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		mmi.visibility_range_end = 340.0
		group.add_child(mmi)
	# GIS roads as one MultiMesh too (was 1080 separate shadow-casting boxes).
	var road_xf: Array[Transform3D] = []
	for r in MiassGisData.ROADS:
		var a := Vector2(float(r[0]), float(r[1])); var c := Vector2(float(r[2]), float(r[3]))
		var mid := (a + c) * 0.5; var length := a.distance_to(c)
		if length > 1.0:
			var yaw := -atan2(c.y - a.y, c.x - a.x)
			road_xf.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(length, 0.12, 7.0)), Vector3(mid.x, 0.14, mid.y)))
	var road_mm := MultiMesh.new()
	road_mm.transform_format = MultiMesh.TRANSFORM_3D
	var road_unit := BoxMesh.new(); road_unit.size = Vector3.ONE; road_mm.mesh = road_unit
	road_mm.instance_count = road_xf.size()
	for i in road_xf.size():
		road_mm.set_instance_transform(i, road_xf[i])
	var road_mmi := MultiMeshInstance3D.new(); road_mmi.multimesh = road_mm
	var road_mat := StandardMaterial3D.new()
	road_mat.albedo_texture = load("res://textures/road_asphalt.png")
	road_mat.uv1_triplanar = true
	road_mat.uv1_world_triplanar = true
	road_mat.uv1_scale = Vector3(0.25, 0.25, 0.25)
	road_mat.roughness = 0.92
	road_mmi.material_override = road_mat
	road_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	road_mmi.visibility_range_end = 340.0
	group.add_child(road_mmi)
	# Junction discs for GIS roads (same stitching as old town):
	# box segments leave corner holes where centrelines meet.
	var ep_clusters: Array = []
	for r in MiassGisData.ROADS:
		for ep in [Vector2(float(r[0]), float(r[1])),
				Vector2(float(r[2]), float(r[3]))]:
			var found := -1
			for ci in ep_clusters.size():
				if ep.distance_to(ep_clusters[ci][0]) <= 1.6:
					found = ci
					break
			if found < 0:
				ep_clusters.append([ep, 1])
			else:
				ep_clusters[found][1] += 1
	var disc_xf: Array[Transform3D] = []
	for cl in ep_clusters:
		if int(cl[1]) >= 2:
			disc_xf.append(Transform3D(
				Basis.IDENTITY.scaled(Vector3(3.5, 0.12, 3.5)),
				Vector3(cl[0].x, 0.14, cl[0].y)))
	if not disc_xf.is_empty():
		var disc_mm := MultiMesh.new()
		disc_mm.transform_format = MultiMesh.TRANSFORM_3D
		var disc_mesh := CylinderMesh.new()
		disc_mesh.top_radius = 1.0
		disc_mesh.bottom_radius = 1.0
		disc_mesh.height = 1.0
		disc_mesh.radial_segments = 16
		disc_mm.mesh = disc_mesh
		disc_mm.instance_count = disc_xf.size()
		for i in disc_xf.size():
			disc_mm.set_instance_transform(i, disc_xf[i])
		var disc_mmi := MultiMeshInstance3D.new()
		disc_mmi.multimesh = disc_mm
		disc_mmi.material_override = road_mat
		disc_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		disc_mmi.visibility_range_end = 340.0
		group.add_child(disc_mmi)
