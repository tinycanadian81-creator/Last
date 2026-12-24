extends RefCounted
class_name MiassCityBuilder

static func build(world_root: Node3D, voxel_sys: Node, physics: Node, foliage: Node, effects: Node) -> Dictionary:
	var group := Node3D.new()
	group.name = "MiassCityAndUralPlant"
	world_root.add_child(group)

	var mat_prospekt := ExternalAssetLoader.make_road_material("road_2x2", "asphalt_prospekt", Vector2(28.0, 1.0), 0.72)
	var mat_avenue := ExternalAssetLoader.make_road_material("road_main", "asphalt_avenue", Vector2(26.0, 1.0), 0.76)
	var mat_sidewalk := ProceduralTextures.make_material("sidewalk", Color.WHITE, 0.88, 0.02, Vector2(36.0, 36.0))
	var mat_xwalk := ProceduralTextures.make_material("crosswalk", Color.WHITE, 0.78, 0.02, Vector2(1.0, 1.0))
	var mat_water := ProceduralTextures.make_material("water", Color.WHITE, 0.14, 0.22, Vector2(18.0, 2.0))
	var mat_concrete := ProceduralTextures.make_material("panel_concrete", Color.WHITE, 0.86, 0.04, Vector2(4.0, 2.0))
	var mat_soviet := ProceduralTextures.make_material("panel_soviet", Color.WHITE, 0.84, 0.02, Vector2(4.0, 3.0))
	var mat_brick := ProceduralTextures.make_material("brick_red", Color.WHITE, 0.85, 0.02, Vector2(4.0, 2.0))
	var mat_ochre := ProceduralTextures.make_material("brick_ochre", Color.WHITE, 0.84, 0.02, Vector2(4.0, 2.0))
	var mat_metal := ProceduralTextures.make_material("corrugated_metal", Color.WHITE, 0.52, 0.38, Vector2(6.0, 3.0))
	var mat_plant_floor := ExternalAssetLoader.make_road_material("road_yard", "asphalt", Vector2(18.0, 10.0), 0.84)

	var road_meshes: Array[MeshInstance3D] = []

	var prospekt := _box(Vector3(296.0, 0.07, 13.0), mat_prospekt, false)
	prospekt.position = Vector3(0.0, 0.025, 0.0)
	group.add_child(prospekt)
	road_meshes.append(prospekt)

	for az in [-62.0, 51.0, 104.0]:
		var av := _box(Vector3(296.0, 0.06, 9.5), mat_avenue, false)
		av.position = Vector3(0.0, 0.02, az)
		group.add_child(av)
		road_meshes.append(av)

	for sx in [-114.0, -61.0, 61.0, 114.0]:
		var st := _box(Vector3(296.0, 0.06, 9.5), mat_avenue, false)
		st.rotation_degrees.y = 90.0
		st.position = Vector3(sx, 0.021, 0.0)
		group.add_child(st)
		road_meshes.append(st)

	for cx in [-61.0, 0.0, 61.0]:
		for cw_off in [-8.0, 8.0]:
			var cw := _box(Vector3(3.2, 0.08, 12.2), mat_xwalk, false)
			cw.position = Vector3(cx + cw_off, 0.032, 0.0)
			group.add_child(cw)

	var plaza_s := _box(Vector3(106.0, 0.05, 40.0), mat_sidewalk, false)
	plaza_s.position = Vector3(0.0, 0.015, 27.0)
	group.add_child(plaza_s)
	var plaza_n := _box(Vector3(106.0, 0.05, 46.0), mat_sidewalk, false)
	plaza_n.position = Vector3(0.0, 0.015, -31.0)
	group.add_child(plaza_n)

	var dk_main := _box(Vector3(34.0, 10.5, 20.0), mat_ochre)
	dk_main.position = Vector3(0.0, 5.25, -44.0)
	group.add_child(dk_main)
	physics.register_box(0.0, -44.0, 17.2, 10.2)
	var dk_fly := _box(Vector3(18.0, 5.5, 10.0), mat_soviet)
	dk_fly.position = Vector3(0.0, 13.0, -46.0)
	group.add_child(dk_fly)
	for col_i in 6:
		var col := CylinderMesh.new(); col.top_radius = 0.45; col.bottom_radius = 0.5; col.height = 8.0
		var cmi := MeshInstance3D.new(); cmi.mesh = col; cmi.material_override = mat_soviet
		cmi.position = Vector3(-12.5 + float(col_i) * 5.0, 4.0, -33.2)
		group.add_child(cmi)

	var f_rim := CylinderMesh.new(); f_rim.top_radius = 5.4; f_rim.bottom_radius = 5.6; f_rim.height = 0.9; f_rim.radial_segments = 16
	var f_mi := MeshInstance3D.new(); f_mi.mesh = f_rim; f_mi.material_override = mat_concrete; f_mi.position = Vector3(0.0, 0.45, -17.0)
	group.add_child(f_mi)
	var f_wat := CylinderMesh.new(); f_wat.top_radius = 4.9; f_wat.bottom_radius = 4.9; f_wat.height = 0.82
	var fw_mi := MeshInstance3D.new(); fw_mi.mesh = f_wat; fw_mi.material_override = mat_water; fw_mi.position = Vector3(0.0, 0.48, -17.0)
	group.add_child(fw_mi)
	var f_sp := _box(Vector3(1.6, 2.6, 1.6), mat_concrete); f_sp.position = Vector3(0.0, 1.3, -17.0); group.add_child(f_sp)
	physics.register_box(0.0, -17.0, 5.5, 5.5)

	var mat_dial := ProceduralTextures.make_material("clock_dial", Color.WHITE, 0.5)
	for side_x in [-36.0, 36.0]:
		var tw := _box(Vector3(5.2, 17.5, 5.2), mat_ochre)
		tw.position = Vector3(side_x, 8.75, -24.0)
		group.add_child(tw)
		var dial := _box(Vector3(2.8, 2.8, 0.2), mat_dial)
		dial.position = Vector3(side_x, 14.5, -21.3)
		group.add_child(dial)
		physics.register_box(side_x, -24.0, 2.7, 2.7)

	var canal := _box(Vector3(296.0, 0.25, 11.5), mat_water, false)
	canal.position = Vector3(0.0, 0.01, -73.0)
	group.add_child(canal)
	for bx in [-61.0, 61.0]:
		var bridge := _box(Vector3(11.0, 0.45, 14.0), mat_concrete)
		bridge.position = Vector3(bx, 0.22, -73.0)
		group.add_child(bridge)
		for rx in [-5.3, 5.3]:
			var par := _box(Vector3(0.45, 1.1, 14.0), mat_concrete)
			par.position = Vector3(bx + rx, 0.8, -73.0)
			group.add_child(par)

	var rail_bed := _box(Vector3(296.0, 0.14, 5.5), ProceduralTextures.make_material("dirt", Color(0.65, 0.62, 0.58), 0.9, 0.0, Vector2(40.0, 1.0)), false)
	rail_bed.position = Vector3(0.0, 0.05, -86.0)
	group.add_child(rail_bed)
	var mat_steel := StandardMaterial3D.new(); mat_steel.albedo_color = Color(0.30, 0.31, 0.33); mat_steel.metallic = 0.7
	for rz in [-86.7, -85.3]:
		var rail := _box(Vector3(296.0, 0.12, 0.12), mat_steel, false)
		rail.position = Vector3(0.0, 0.14, rz)
		group.add_child(rail)
	var car_colors := [Color(0.42, 0.19, 0.14), Color(0.24, 0.32, 0.22), Color(0.25, 0.28, 0.33), Color(0.55, 0.44, 0.20)]
	var car_xs := [-128.0, -112.0, -96.0, -28.0, -12.0, 4.0, 20.0, 36.0, 88.0, 104.0, 120.0]
	for ci in car_xs.size():
		var cx: float = float(car_xs[ci])
		var cm := StandardMaterial3D.new(); cm.albedo_color = car_colors[ci % car_colors.size()]; cm.roughness = 0.72
		var car := _box(Vector3(12.5, 3.2, 3.1), cm)
		car.position = Vector3(cx, 2.0, -86.0)
		group.add_child(car)
		physics.register_box(cx, -86.0, 6.4, 1.7)

	var plant_floor := _box(Vector3(280.0, 0.04, 56.0), mat_plant_floor, false)
	plant_floor.position = Vector3(0.0, 0.015, -119.0)
	group.add_child(plant_floor)

	for gx in [-67.5, -54.5]:
		var pier := _box(Vector3(2.4, 6.2, 3.0), mat_concrete)
		pier.position = Vector3(gx, 3.1, -93.0)
		group.add_child(pier)
		physics.register_box(gx, -93.0, 1.3, 1.6)
	var arch_top := _box(Vector3(16.0, 2.1, 3.0), mat_concrete)
	arch_top.position = Vector3(-61.0, 6.8, -93.0)
	group.add_child(arch_top)
	var banner := _box(Vector3(14.0, 1.6, 0.25), ProceduralTextures.make_material("sign_ural", Color.WHITE, 0.55))
	banner.position = Vector3(-61.0, 6.85, -91.4)
	group.add_child(banner)

	var admin := _box(Vector3(34.0, 16.5, 11.5), mat_soviet)
	admin.position = Vector3(-24.0, 8.25, -114.0)
	group.add_child(admin)
	physics.register_box(-24.0, -114.0, 17.2, 5.9)
	var miass_b := _box(Vector3(11.0, 1.8, 0.3), ProceduralTextures.make_material("sign_miass", Color.WHITE, 0.5))
	miass_b.position = Vector3(-24.0, 17.4, -108.3)
	group.add_child(miass_b)

	for hx in [34.0, 84.0]:
		var hall := _box(Vector3(40.0, 9.8, 22.0), mat_metal)
		hall.position = Vector3(hx, 4.9, -114.0)
		group.add_child(hall)
		physics.register_box(hx, -114.0, 20.2, 11.2)
	var hall_back := _box(Vector3(58.0, 8.8, 16.0), mat_brick)
	hall_back.position = Vector3(44.0, 4.4, -137.0)
	group.add_child(hall_back)
	physics.register_box(44.0, -137.0, 29.2, 8.2)

	for ch_x in [10.0, 90.0]:
		var stack := CylinderMesh.new(); stack.top_radius = 1.1; stack.bottom_radius = 2.0; stack.height = 24.0
		var smi := MeshInstance3D.new(); smi.mesh = stack; smi.material_override = mat_brick
		smi.position = Vector3(ch_x, 12.0, -128.0)
		group.add_child(smi)
		physics.register_box(ch_x, -128.0, 2.2, 2.2)
		if effects != null:
			effects.add_smokestack(Vector3(ch_x, 24.2, -128.0))

	var bld_specs := _get_30_buildings()
	var balcony_xforms: Array[Transform3D] = []
	var dark_win_xforms: Array[Transform3D] = []
	var lit_win_xforms: Array[Transform3D] = []
	var fire_win_xforms: Array[Transform3D] = []
	var bld_overlay_map: Dictionary = {}

	for bi in bld_specs.size():
		var bs: Dictionary = bld_specs[bi]
		var bx: float = float(bs["x"])
		var bz: float = float(bs["z"])
		var bw: float = float(bs["w"])
		var bd: float = float(bs["d"])
		var floors: int = int(bs["floors"])
		var bh := float(floors) * 3.1
		var col: Color = bs["color"]
		var has_fire: bool = bool(bs["fire"])

		var b_id: int = voxel_sys.register_building(bx, bz, bw, bh, bd, col)
		var b_bal := []
		var b_dark := []
		var b_lit := []
		var b_fire := []

		for fl in floors:
			var wy := 1.7 + float(fl) * 3.1
			var cols := maxi(2, int(bw / 3.6))
			for ci in cols:
				var wx := bx - bw * 0.5 + 1.8 + float(ci) * (bw - 3.6) / maxf(1.0, float(cols - 1))
				for sz_v in [-1.0, 1.0]:
					var side_z: float = float(sz_v)
					var wz: float = bz + side_z * (bd * 0.5 + 0.08)
					var roll := ((bi * 7 + fl * 5 + ci * 3 + int(side_z + 2)) % 11)
					var xf := Transform3D(Basis(), Vector3(wx, wy, wz))
					if has_fire and fl == (floors - 2) and ci == 1 and side_z > 0:
						fire_win_xforms.append(xf)
						b_fire.append(fire_win_xforms.size() - 1)
						if effects != null:
							effects.add_ambient_fire(Vector3(wx, wy, wz + 0.35), 0.9)
					elif roll <= 2:
						lit_win_xforms.append(xf)
						b_lit.append(lit_win_xforms.size() - 1)
					else:
						dark_win_xforms.append(xf)
						b_dark.append(dark_win_xforms.size() - 1)
					if fl > 0 and ((ci + bi) % 3 == 0):
						var bal_xf := Transform3D(Basis(), Vector3(wx, wy - 0.85, wz + side_z * 0.48))
						balcony_xforms.append(bal_xf)
						b_bal.append(balcony_xforms.size() - 1)
		bld_overlay_map[b_id] = {"bal": b_bal, "dark": b_dark, "lit": b_lit, "fire": b_fire}

	var mm_bal := _make_overlay_mm(BoxMesh.new(), Vector3(2.1, 0.92, 0.85), mat_concrete, balcony_xforms, group)
	var mat_w_dark := StandardMaterial3D.new(); mat_w_dark.albedo_color = Color(0.08, 0.11, 0.14); mat_w_dark.roughness = 0.25
	var mm_dark := _make_overlay_mm(BoxMesh.new(), Vector3(1.35, 1.45, 0.12), mat_w_dark, dark_win_xforms, group)
	var mat_w_lit := StandardMaterial3D.new(); mat_w_lit.albedo_color = Color(1.0, 0.84, 0.48); mat_w_lit.emission_enabled = true; mat_w_lit.emission = Color(1.0, 0.78, 0.34); mat_w_lit.emission_energy_multiplier = 1.65
	var mm_lit := _make_overlay_mm(BoxMesh.new(), Vector3(1.35, 1.45, 0.12), mat_w_lit, lit_win_xforms, group)
	var mat_w_fire := StandardMaterial3D.new(); mat_w_fire.albedo_color = Color(1.0, 0.44, 0.10); mat_w_fire.emission_enabled = true; mat_w_fire.emission = Color(1.0, 0.36, 0.06); mat_w_fire.emission_energy_multiplier = 2.8
	var mm_fire := _make_overlay_mm(BoxMesh.new(), Vector3(1.45, 1.55, 0.15), mat_w_fire, fire_win_xforms, group)

	# Batched rooftop silhouettes (AC vents / elevator huts) in 1 extra draw call.
	var roof_xforms: Array[Transform3D] = []
	for bi in bld_specs.size():
		var bs: Dictionary = bld_specs[bi]
		var rbx: float = float(bs["x"])
		var rbz: float = float(bs["z"])
		var rbh: float = float(int(bs["floors"])) * 3.1
		var rx_off := -3.2 if (bi % 2 == 0) else 3.2
		roof_xforms.append(Transform3D(Basis(), Vector3(rbx + rx_off, rbh + 0.55, rbz - 1.2)))
		roof_xforms.append(Transform3D(Basis().scaled(Vector3(0.55, 0.55, 0.55)), Vector3(rbx - rx_off * 0.85, rbh + 0.30, rbz + 1.8)))
	_make_overlay_mm(BoxMesh.new(), Vector3(3.4, 1.1, 2.8), mat_concrete, roof_xforms, group)

	voxel_sys.bind_overlay_meshes(mm_bal, mm_dark, mm_lit, mm_fire, bld_overlay_map)

	_place_external_city_assets(group, physics)

	if foliage != null:
		for ti in 44:
			var tx := -132.0 + float(ti) * 6.0
			var tz := -66.0 if (ti % 3 == 0) else (12.0 if ti % 3 == 1 else 42.0)
			if absf(tx) < 28.0 and absf(tz - 20.0) < 12.0:
				continue
			foliage.add_tree(Vector3(tx, 0.0, tz), ti % 3)

	return {
		"group": group,
		"road_meshes": road_meshes,
		# Active Mission 3 rendezvous on the east plaza street; preserves objective text (X:58, Z:-40) and route.
		"factory_pickup": Vector3(58.0, 0.0, -40.0),
		# Physical courtyard in front of the northern «МИАСС» admin building inside the «УРАЛ» plant yard.
		"factory_directors_pos": Vector3(-24.0, 0.0, -101.0),
		"skver_outpost_pos": Vector3(-26.0, 0.0, 20.0),
	}

static func _place_external_city_assets(group: Node3D, physics: Node) -> void:
	# Real shopping mall from Drive assets (south-east plaza edge)
	var mall := ExternalAssetLoader.instantiate_normalized("res://models/external/shopping_mall.glb", 26.0, "max_xz", false, 0.0)
	if mall != null:
		mall.position = Vector3(36.0, 0.0, 24.0)
		group.add_child(mall)
		physics.register_box(36.0, 24.0, 12.5, 9.0)

	# Real little shops along the central prospekt & avenues
	var shop_spots := [
		Vector3(-120.0, 0.0, 16.5),
		Vector3(-76.0, 0.0, 16.5),
		Vector3(76.0, 0.0, 16.5),
		Vector3(120.0, 0.0, -16.5),
	]
	for si in shop_spots.size():
		var sp: Vector3 = shop_spots[si]
		var shop := ExternalAssetLoader.instantiate_normalized("res://models/external/little_shop.glb", 10.5, "max_xz", false, 180.0 if sp.z < 0.0 else 0.0)
		if shop != null:
			shop.position = sp
			group.add_child(shop)
			physics.register_box(sp.x, sp.z, 5.0, 4.0)

	# Real Russian city fence segments lining canal promenade & city park
	for fx in [-102.0, -92.0, -82.0, -40.0, -30.0, -20.0, -10.0, 0.0, 10.0, 20.0, 30.0, 40.0, 82.0, 92.0, 102.0]:
		var fence := ExternalAssetLoader.instantiate_normalized("res://models/external/russian_city_fence.glb", 8.4, "width_x", false, 0.0)
		if fence != null:
			fence.position = Vector3(fx, 0.0, -66.8)
			group.add_child(fence)
			physics.register_box(fx, -66.8, 4.2, 0.4)

static func _make_overlay_mm(bm: BoxMesh, sz: Vector3, mat: Material, xforms: Array[Transform3D], parent: Node3D) -> MultiMeshInstance3D:
	bm.size = sz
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
	parent.add_child(mmi)
	return mmi

static func _get_30_buildings() -> Array[Dictionary]:
	var palette := [
		Color(0.68, 0.63, 0.56),
		Color(0.62, 0.44, 0.34),
		Color(0.72, 0.62, 0.44),
		Color(0.55, 0.57, 0.58),
		Color(0.65, 0.52, 0.45),
	]
	var coords := [
		[-134, -28, 16, 12, 4, true], [-134, -46, 18, 11, 5, false], [-88, -26, 20, 12, 5, true], [-88, -46, 18, 12, 4, false],
		[88, -26, 20, 12, 5, false], [88, -46, 18, 12, 4, true], [134, -28, 16, 12, 5, false], [134, -46, 16, 12, 4, false],
		[-134, 24, 16, 12, 5, false], [-134, 78, 18, 12, 4, true], [-88, 24, 20, 12, 5, true], [-88, 78, 22, 12, 5, false],
		[-36, 78, 22, 12, 5, false], [36, 78, 22, 12, 5, true], [88, 24, 20, 12, 4, false], [88, 78, 20, 12, 5, false],
		[134, 24, 16, 12, 5, true], [134, 78, 16, 12, 4, false], [-134, 128, 18, 12, 4, false], [-88, 128, 20, 12, 5, true],
		[-36, 128, 22, 12, 5, false], [36, 128, 22, 12, 5, false], [88, 128, 20, 12, 4, true], [134, 128, 18, 12, 5, false],
		[-88, -108, 18, 12, 4, false], [-88, -134, 20, 12, 3, false], [132, -108, 18, 12, 4, false], [132, -134, 18, 12, 3, true],
		[-38, 34, 16, 10, 4, false], [38, 34, 16, 10, 4, true],
	]
	var out: Array[Dictionary] = []
	for i in coords.size():
		var c: Array = coords[i]
		out.append({
			"x": float(c[0]), "z": float(c[1]), "w": float(c[2]), "d": float(c[3]),
			"floors": int(c[4]), "fire": bool(c[5]), "color": palette[i % palette.size()]
		})
	return out

static func _box(sz: Vector3, mat: Material, shadow: bool = true) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = sz
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
