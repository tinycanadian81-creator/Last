extends RefCounted
class_name MilitaryBaseBuilder

## Start-location switch: true = reference GLB base (MilitaryBaseModel),
## false = old procedural base below. Terrain, highway, outpost, repair pad
## and base-upgrade visuals are shared by both paths so missions keep the
## same contract (spawn, boom pivot, commander NPC, repair pad, upgrades).
const USE_REFERENCE_BASE_MODEL := true
static var _guard_segments: Array = []
static var wind_mats: Array = []

static var _voxels: Node = null
# Stary Gorod district rect (MiassOldTownBuilder): keep scatter decor,
# ridge peaks and roadside houses out of the real street layout.
static func _in_oldtown(x: float, z: float) -> bool:
	return x > -805.0 and x < -335.0 and z > 4.0 and z < 325.0

static func build(world_root: Node3D, physics: Node, effects: Node, foliage: Node = null, voxel_sys: Node = null) -> Dictionary:
	_voxels = voxel_sys
	var group := Node3D.new()
	group.name = "BaseAndHighways"
	world_root.add_child(group)

	var mat_grass := ExternalAssetLoader.make_road_material("grass_real", "grass", Vector2(72.0, 34.0), 0.92)
	var mat_dirt := ProceduralTextures.make_material("dirt", Color.WHITE, 0.92, 0.0, Vector2(18.0, 2.0))
	var mat_dirt_sq := ProceduralTextures.make_material("dirt", Color.WHITE, 0.92, 0.0, Vector2(3.0, 3.0))
	var mat_asphalt := ExternalAssetLoader.make_road_material("road_main", "asphalt_prospekt", Vector2(14.0, 1.0), 0.78)
	var mat_asphalt_plain := ExternalAssetLoader.make_road_material("road_yard", "asphalt", Vector2(10.0, 10.0), 0.84)
	var mat_parade := ProceduralTextures.make_material("parade_ground", Color.WHITE, 0.80, 0.02, Vector2(1.0, 1.0))
	var mat_concrete := ProceduralTextures.make_material("panel_concrete", Color(0.84, 0.84, 0.83), 0.88, 0.02, Vector2(3.0, 2.0))
	var mat_po2 := ProceduralTextures.make_material("po2_fence", Color.WHITE, 0.88, 0.02, Vector2(1.0, 1.0))
	var mat_helipad := ProceduralTextures.make_material("helipad_pad", Color.WHITE, 0.84, 0.04, Vector2(1.0, 1.0))
	var mat_brick := ProceduralTextures.make_material("brick_red", Color.WHITE, 0.86, 0.02, Vector2(4.0, 2.4))
	var mat_brick_sm := ProceduralTextures.make_material("brick_red", Color.WHITE, 0.86, 0.02, Vector2(2.6, 1.4))
	var mat_metal := ProceduralTextures.make_material("corrugated_metal", Color.WHITE, 0.56, 0.34, Vector2(3.0, 2.0))
	var mat_roof_rust := ProceduralTextures.make_material("roof_rust", Color.WHITE, 0.72, 0.24, Vector2(2.5, 2.0))
	var mat_roof_slate := ProceduralTextures.make_material("roof_slate", Color.WHITE, 0.82, 0.08, Vector2(3.0, 2.0))
	var mat_wood := ProceduralTextures.make_material("wood_log", Color.WHITE, 0.86, 0.02, Vector2(2.0, 1.5))
	var mat_sandbag := ProceduralTextures.make_material("sandbag_wall", Color.WHITE, 0.92, 0.0, Vector2(2.0, 1.0))
	var mat_water := ProceduralTextures.make_material("water", Color.WHITE, 0.14, 0.22, Vector2(2.0, 1.0))
	var mat_sidewalk := ProceduralTextures.make_material("sidewalk", Color.WHITE, 0.88, 0.02, Vector2(4.0, 4.0))

	var mat_dark := StandardMaterial3D.new(); mat_dark.albedo_color = Color(0.15, 0.16, 0.18); mat_dark.roughness = 0.62; mat_dark.metallic = 0.35
	var mat_win := StandardMaterial3D.new(); mat_win.albedo_color = Color(0.10, 0.14, 0.19); mat_win.roughness = 0.18; mat_win.metallic = 0.35
	var mat_lintel := StandardMaterial3D.new(); mat_lintel.albedo_color = Color(0.68, 0.68, 0.65); mat_lintel.roughness = 0.84
	var mat_tar_roof := StandardMaterial3D.new(); mat_tar_roof.albedo_color = Color(0.22, 0.23, 0.24); mat_tar_roof.roughness = 0.92
	var mat_rust_steel := StandardMaterial3D.new(); mat_rust_steel.albedo_color = Color(0.42, 0.20, 0.14); mat_rust_steel.roughness = 0.72; mat_rust_steel.metallic = 0.30
	var mat_olive_steel := StandardMaterial3D.new(); mat_olive_steel.albedo_color = Color(0.26, 0.33, 0.20); mat_olive_steel.roughness = 0.68; mat_olive_steel.metallic = 0.24
	var mat_silver := StandardMaterial3D.new(); mat_silver.albedo_color = Color(0.50, 0.52, 0.54); mat_silver.roughness = 0.48; mat_silver.metallic = 0.56
	var mat_white := StandardMaterial3D.new(); mat_white.albedo_color = Color(0.82, 0.84, 0.86); mat_white.roughness = 0.62
	var mat_red_tower := StandardMaterial3D.new(); mat_red_tower.albedo_color = Color(0.76, 0.20, 0.16); mat_red_tower.roughness = 0.58; mat_red_tower.metallic = 0.3
	var mat_lamp_glow := StandardMaterial3D.new(); mat_lamp_glow.albedo_color = Color(1.0, 0.92, 0.74); mat_lamp_glow.emission_enabled = true; mat_lamp_glow.emission = Color(1.0, 0.88, 0.64); mat_lamp_glow.emission_energy_multiplier = 2.0

	# World meadow terrain
	var terrain := _box(Vector3(1750.0, 0.4, 460.0), mat_grass, false)
	terrain.position = Vector3(-650.0, -0.22, 0.0)
	group.add_child(terrain)

	var boom_pivot: Node3D = null
	var cmd_npc: Node3D = null
	var base_model_data: Dictionary = {}
	if USE_REFERENCE_BASE_MODEL:
		base_model_data = MilitaryBaseModel.build(group, physics)
		# The detailed Mi-24 from the model is the flyable helicopter and parks
		# on the model's own helipad slab; no second procedural helicopter or
		# extra pad is built on top of the reference base.
		var gate_kit := _build_boom_and_commander(group, Vector3(-1375.9, 1.15, -4.4), Vector3(-1386.0, 0.0, 3.5))
		boom_pivot = gate_kit["boom_pivot"]
		cmd_npc = gate_kit["cmd_npc"]
	else:
		# Perimeter rutted dirt ring road outside base walls + muddy puddles
		for ds in [
			[Vector3(-1406.0, 0.015, -40.5), Vector3(92.0, 0.04, 7.5)],
			[Vector3(-1406.0, 0.015, 42.5), Vector3(92.0, 0.04, 7.5)],
			[Vector3(-1448.5, 0.015, 1.0), Vector3(7.5, 0.04, 88.0)],
			[Vector3(-1363.5, 0.015, 1.0), Vector3(7.5, 0.04, 88.0)],
		]:
			var dr := _box(ds[1], mat_dirt_sq, false)
			dr.position = ds[0]
			group.add_child(dr)
		for pp in [Vector3(-1364.0, 0.04, 18.0), Vector3(-1386.0, 0.04, 42.0), Vector3(-1448.0, 0.04, -14.0), Vector3(-1418.0, 0.04, -40.5)]:
			var pud := _box(Vector3(4.2, 0.02, 2.4), mat_water, false)
			pud.position = pp
			group.add_child(pud)

		# Base asphalt pad
		var base_pad := _box(Vector3(72.0, 0.06, 72.0), mat_asphalt_plain, false)
		base_pad.position = Vector3(-1406.0, 0.01, 1.0)
		group.add_child(base_pad)

		# HQ lawn & concrete curb island
		var hq_curb := _box(Vector3(19.0, 0.14, 15.5), mat_sidewalk, false)
		hq_curb.position = Vector3(-1423.5, 0.05, -20.5)
		group.add_child(hq_curb)
		var hq_lawn := _box(Vector3(15.0, 0.08, 4.2), mat_grass, false)
		hq_lawn.position = Vector3(-1423.5, 0.08, -13.0)
		group.add_child(hq_lawn)

		# Parade Ground (Плац) with white formation markings + curved streetlamps
		var parade := _box(Vector3(23.0, 0.04, 17.0), mat_parade, false)
		parade.position = Vector3(-1404.0, 0.032, -1.5)
		group.add_child(parade)
		for lp in [Vector3(-1413.0, 0.0, -9.8), Vector3(-1395.0, 0.0, -9.8), Vector3(-1413.0, 0.0, 7.2)]:
			_build_streetlamp(group, lp, mat_dark, mat_lamp_glow)

		# Perimeter PO-2 ribbed concrete slab fence + pillars + barbed wire
		_build_po2_perimeter(group, physics, mat_po2, mat_concrete, mat_dark, mat_rust_steel)

		# 4 X-braced Guard Watchtowers at corners
		for wt in [Vector3(-1439.5, 0.0, -32.5), Vector3(-1439.5, 0.0, 34.5), Vector3(-1372.5, 0.0, -32.5), Vector3(-1372.5, 0.0, 34.5)]:
			_build_watchtower(group, physics, wt, mat_wood, mat_dark, mat_win, mat_roof_rust, mat_lamp_glow)

		# 3-Story Weathered Brick HQ Building (Штаб) with fire escape, porch, sat dish, comms tower & flagpole
		_build_hq_building(group, physics, Vector3(-1423.5, 0.0, -21.0), mat_brick, mat_lintel, mat_win, mat_tar_roof, mat_rust_steel, mat_white, mat_red_tower, mat_dark)

		# Flagpole with Russian tricolor in front of HQ
		var pole := _box(Vector3(0.14, 9.2, 0.14), mat_white)
		pole.position = Vector3(-1415.5, 4.6, -12.6)
		group.add_child(pole)
		var flag_cols: Array[Color] = [Color(0.95, 0.96, 0.98), Color(0.12, 0.30, 0.72), Color(0.82, 0.16, 0.16)]
		for fi in 3:
			var fm := StandardMaterial3D.new(); fm.albedo_color = flag_cols[fi]; fm.roughness = 0.75
			var stripe := _box(Vector3(2.5, 0.48, 0.08), fm)
			stripe.position = Vector3(-1414.25, 8.7 - float(fi) * 0.48, -12.6)
			group.add_child(stripe)

		# 2-Story Weathered Brick Barracks (Казарма)
		_build_barracks_building(group, physics, Vector3(-1403.0, 0.0, -27.2), mat_brick, mat_lintel, mat_win, mat_tar_roof, mat_dark)

		# 3 Connected Ribbed Steel Vehicle Hangars (Автопарк) with parked vehicles inside
		_build_hangar_complex(group, physics, Vector3(-1383.5, 0.0, -22.5), mat_metal, mat_dark, mat_wood, mat_olive_steel)

		# 1-Story Brick Duty Building (West side) + Rusty Corrugated Workshop Shed (SW)
		_build_duty_house(group, physics, Vector3(-1430.5, 0.0, 5.0), mat_brick_sm, mat_lintel, mat_win, mat_roof_slate)
		_build_rusty_shed(group, physics, Vector3(-1427.0, 0.0, 21.5), Vector3(12.5, 3.3, 6.2), mat_roof_rust, mat_wood, mat_win)

		# Twin Horizontal Fuel Cisterns (ГСМ), Red/White Lattice Radar Tower, Container & 2 Rusty Warehouses
		_build_fuel_and_comms_compound(group, physics, mat_silver, mat_brick_sm, mat_rust_steel, mat_red_tower, mat_white, mat_olive_steel, mat_roof_rust, mat_wood, mat_dark)

		# U-shaped Sandbag Revetment + Spare Tigr inside
		_build_sandbag_revetment(group, physics, Vector3(-1397.0, 0.0, 10.2), mat_sandbag)
		var rev_tigr := TigrBuilder.build("commander")
		var rt_root: Node3D = rev_tigr["root"]
		rt_root.position = Vector3(-1397.0, 0.0, 10.4)
		rt_root.rotation.y = -PI * 0.45
		group.add_child(rt_root)

		# Concrete helipad for the rollback procedural base
		var helipad_base := _box(Vector3(14.8, 0.14, 14.8), mat_concrete, false)
		helipad_base.position = Vector3(-1382.5, 0.02, 21.5)
		group.add_child(helipad_base)
		var helipad := _box(Vector3(13.6, 0.08, 13.6), mat_helipad, false)
		helipad.position = Vector3(-1382.5, 0.075, 21.5)
		group.add_child(helipad)
		var mat_cone := StandardMaterial3D.new(); mat_cone.albedo_color = Color(0.92, 0.34, 0.12)
		for cx in [-1389.2, -1375.8]:
			for cz in [14.8, 28.2]:
				var marker := _box(Vector3(0.35, 0.35, 0.35), mat_cone)
				marker.position = Vector3(cx, 0.25, cz)
				group.add_child(marker)
		_build_crate_and_drum_pile(group, Vector3(-1375.5, 0.0, 11.5), mat_wood, mat_olive_steel, mat_dark)

		# Decorative squad standing in formation along North edge of Parade Ground
		_build_parade_formation(group, Vector3(-1407.5, 0.04, -8.5))

		# KPP #1 Guard Booth + Overhanging Roof + Boom Barrier + Commander NPC + Outer Barriers & Bunker
		var kpp := _box(Vector3(4.2, 3.0, 4.4), mat_concrete)
		kpp.position = Vector3(-1371.5, 1.5, -7.8)
		group.add_child(kpp)
		var kpp_roof := _box(Vector3(4.9, 0.28, 5.1), mat_roof_rust)
		kpp_roof.position = Vector3(-1371.5, 3.12, -7.8)
		group.add_child(kpp_roof)
		var kpp_win := _box(Vector3(4.28, 0.95, 2.8), mat_win)
		kpp_win.position = Vector3(-1371.5, 1.95, -7.8)
		group.add_child(kpp_win)
		physics.register_box(-1371.5, -7.8, 2.2, 2.3)

		var kpp_sign := _box(Vector3(0.15, 0.85, 2.8), ProceduralTextures.make_material("sign_kpp", Color.WHITE, 0.6))
		kpp_sign.position = Vector3(-1369.25, 2.7, -7.8)
		group.add_child(kpp_sign)

		boom_pivot = Node3D.new()
		boom_pivot.position = Vector3(-1370.0, 1.25, -4.8)
		group.add_child(boom_pivot)
		for bi in 6:
			var bm := StandardMaterial3D.new()
			bm.albedo_color = Color(0.92, 0.16, 0.14) if (bi % 2 == 0) else Color(0.96, 0.96, 0.96)
			var seg := _box(Vector3(0.14, 0.14, 1.65), bm)
			seg.position = Vector3(0.0, 0.0, 0.85 + float(bi) * 1.65)
			boom_pivot.add_child(seg)

		cmd_npc = _build_commander_npc()
		cmd_npc.position = Vector3(-1375.8, 0.0, -4.4)
		group.add_child(cmd_npc)

	# Concrete anti-tank Jersey barriers outside KPP + outer sandbag post
	for jz in [-6.8, 7.6]:
		var jb := _box(Vector3(3.4, 1.05, 0.85), mat_concrete)
		jb.position = Vector3(-1364.5, 0.52, jz)
		group.add_child(jb)
		physics.register_box(-1364.5, jz, 1.75, 0.48)
	_build_sandbag_revetment(group, physics, Vector3(-1363.8, 0.0, 14.5), mat_sandbag)

	# Highway east from KPP to Mashgorodok outskirts: 2 lanes each way
	# (15.5 m), longer filled stretch with guardrails, a gas station set
	# back from the road with its own driveway, village houses, wrecks
	# and zombie corpses.
	var hw1 := _box(Vector3(1022.0, 0.06, 15.5), mat_asphalt, false) # ~1.5 km base-to-city run
	hw1.position = Vector3(-864.0, 0.02, 0.0)
	group.add_child(hw1)
	var hw2 := _box(Vector3(62.0, 0.06, 15.5), ExternalAssetLoader.make_road_material("road_2x2", "asphalt_prospekt", Vector2(8.0, 1.0), 0.78), false)
	hw2.position = Vector3(-177.0, 0.02, 0.0)
	group.add_child(hw2)
	# Lane markings: double centre line + dashed lane dividers
	var mat_line := StandardMaterial3D.new()
	mat_line.albedo_color = Color(0.88, 0.86, 0.78)
	mat_line.roughness = 0.8
	for seg in [[-864.0, 1022.0], [-177.0, 62.0]]:
		for cz in [-0.35, 0.35]:
			var cl := _box(Vector3(seg[1], 0.02, 0.16), mat_line, false)
			cl.position = Vector3(seg[0], 0.06, cz)
			group.add_child(cl)
		for dz in [-3.9, 3.9]:
			var dx: float = seg[0] - seg[1] * 0.5 + 3.0
			while dx < seg[0] + seg[1] * 0.5 - 2.0:
				var dash := _box(Vector3(2.6, 0.02, 0.16), mat_line, false)
				dash.position = Vector3(dx, 0.06, dz)
				group.add_child(dash)
				dx += 6.0
	# Guardrails from the supplied model, both sides; gap at gas driveway
	_build_guardrails(group, physics, -1372.0, -768.0, -8.6, 0.0, 0.0)
	_build_guardrails(group, physics, -632.0, -356.0, -8.6, -424.0, -396.0) # no guardrail at Stary Sobor entrance
	_build_guardrails(group, physics, -1372.0, -356.0, 8.6, -729.0, -711.0) # gap at Stary Gorod turnoff
	_build_guardrails(group, physics, -206.0, -148.0, -8.6, 0.0, 0.0)
	_build_guardrails(group, physics, -206.0, -148.0, 8.6, 0.0, 0.0)
	# Gas station set back south of the highway + driveway apron
	var drive := _box(Vector3(30.0, 0.055, 26.0), mat_asphalt_plain, false)
	drive.position = Vector3(-410.0, 0.025, -20.0)
	group.add_child(drive)
	var gas_scene: PackedScene = load("res://models/props/gas_station.glb")
	var gas: Node3D = gas_scene.instantiate()
	gas.position = Vector3(-410.0, 0.0, -42.0)
	gas.scale = Vector3(0.88, 0.88, 0.88) # taller: canopy ~5.7 m, building reads at road distance
	gas.rotation.y = PI
	group.add_child(gas)
	for mi in gas.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		(mi as MeshInstance3D).visibility_range_end = 300.0
	physics.register_box(-410.0, -50.0, 16.0, 7.0, 9.0)
	physics.register_box(-410.0, -32.0, 12.0, 3.5, 6.0)
	var gas_sign := _box(Vector3(0.35, 7.5, 0.35), mat_metal)
	gas_sign.position = Vector3(-424.0, 3.75, -11.0)
	group.add_child(gas_sign)
	var gas_sign_top := _box(Vector3(3.4, 1.7, 0.3), mat_red_tower)
	gas_sign_top.position = Vector3(-424.0, 7.6, -11.0)
	group.add_child(gas_sign_top)
	# Village houses along the highway outskirts
	var house_spots := [
		[-452.0, 20.0, 0.1], [-438.0, 23.0, -0.08], [-424.0, 19.0, 0.15],
		[-396.0, 21.0, -0.12], [-380.0, 24.0, 0.05], [-366.0, 19.5, -0.1],
		[-446.0, -21.0, 3.05], [-376.0, -22.0, 3.2], [-362.0, -20.0, 3.0],
	]
	for hi in house_spots.size():
		var hp: Array = house_spots[hi]
		_build_village_house(group, physics, Vector3(hp[0], 0.0, hp[1]), hp[2], hi)
	_build_stary_sobor(group, physics, mat_dirt)
	_build_village_gas(group, physics, mat_dirt)
	_build_po2_fence(group, physics)
	_build_ural_ridge(group)
	_build_roadside_houses(group, physics, effects)
	_scatter_grass(group)
	_scatter_trees(group, physics)
	_place_road_signs(group)
	# Zombie corpses on the road, driveway and by the houses
	var corpse_spots := [
		[-444.0, -2.0, 0.7], [-431.0, 3.5, 2.4], [-418.0, -14.0, 1.2],
		[-405.0, -24.0, 2.9], [-398.0, 1.5, 0.3], [-388.0, -4.5, 1.8],
		[-372.0, 4.0, 2.2], [-436.0, 14.0, 0.9], [-412.0, -33.0, 1.5],
		[-186.0, -3.0, 2.0], [-164.0, 3.0, 0.5],
	]
	for ci in corpse_spots.size():
		var cp: Array = corpse_spots[ci]
		_build_corpse(group, Vector3(cp[0], 0.0, cp[1]), cp[2], ci % 12)
	for dz in [-9.0, 9.0]:
		var teeth := _box(Vector3(2.2, 1.1, 2.2), mat_concrete)
		teeth.position = Vector3(-162.0, 0.55, dz)
		group.add_child(teeth)
		physics.register_box(-162.0, dz, 1.2, 1.2)

	var outpost_root := Node3D.new()
	outpost_root.position = Vector3(88.0, 0.0, 3.0) # DK plaza, east end of prospekt Avtozavodtsev
	group.add_child(outpost_root)
	var outpost_stages := _build_outpost_stages(outpost_root, mat_wood, mat_metal, mat_concrete, mat_dark)

	# Dense perimeter ring of Russian birch & spruce trees matching reference photo
	if foliage != null:
		if USE_REFERENCE_BASE_MODEL:
			# Ring follows the reference-model perimeter (z -70.7..24.7),
			# keeping the east gate / highway corridor clear.
			for ti in 16:
				var tx := -1444.0 + float(ti) * 4.8
				foliage.add_tree(Vector3(tx, 0.0, -76.5), 1 if (ti % 2 == 0) else 0)
				foliage.add_tree(Vector3(tx, 0.0, 30.5), 0 if (ti % 3 == 0) else 1)
			for si in 18:
				var tz := -72.0 + float(si) * 5.8
				foliage.add_tree(Vector3(-1453.5, 0.0, tz), 1 if (si % 2 == 1) else 0)
				if absf(tz) > 10.5:
					foliage.add_tree(Vector3(-458.0, 0.0, tz), 0 if (si % 2 == 0) else 1)
		else:
			for ti in 16:
				var tx := -1444.0 + float(ti) * 4.8
				foliage.add_tree(Vector3(tx, 0.0, -45.5), 1 if (ti % 2 == 0) else 0)
				foliage.add_tree(Vector3(tx, 0.0, 47.5), 0 if (ti % 3 == 0) else 1)
			for si in 14:
				var tz := -38.0 + float(si) * 5.8
				foliage.add_tree(Vector3(-1453.5, 0.0, tz), 1 if (si % 2 == 1) else 0)
				if absf(tz) > 10.5:
					foliage.add_tree(Vector3(-458.0, 0.0, tz), 0 if (si % 2 == 0) else 1)

	if effects != null:
		effects.add_ambient_fire(Vector3(-440.0, 0.8, 7.6), 0.75)
		effects.add_ambient_fire(Vector3(-196.0, 0.8, -8.5), 0.85)

	var repair_pad_pos := MilitaryBaseModel.REPAIR_PAD_POS if USE_REFERENCE_BASE_MODEL else Vector3(-1386.0, 0.0, 12.0)
	_build_repair_pad(group, repair_pad_pos, mat_concrete, mat_dark)
	var upgrade_positions := {}
	if USE_REFERENCE_BASE_MODEL:
		# Placed on open ground inside the reference model, next to the
		# matching buildings (warehouse / repair pad / HQ / barracks).
		upgrade_positions = {
			"armory": Vector3(-1402.4, 0.0, -51.9),
			"repair_bay": repair_pad_pos,
			"comms_hq": Vector3(-1399.0, 0.0, 9.3),
			"barracks": Vector3(-1421.1, 0.0, 5.9),
		}
	var base_upgrade_nodes := _build_base_upgrade_visuals(group, mat_wood, mat_olive_steel, mat_metal, mat_dark, mat_red_tower, mat_white, mat_silver, upgrade_positions)

	return {
		"group": group,
		"boom_pivot": boom_pivot,
		"cmd_npc": cmd_npc,
		"outpost_root": outpost_root,
		"outpost_stages": outpost_stages,
		"road_meshes": [hw1, hw2],
		"repair_pad_pos": repair_pad_pos,
		"base_upgrade_nodes": base_upgrade_nodes,
		"helipad_pos": MilitaryBaseModel.HELIPAD_POS if USE_REFERENCE_BASE_MODEL else Vector3(-1382.5, 0.0, 21.5),
		"base_model_data": base_model_data,
	}

static func _build_boom_and_commander(group: Node3D, pivot_pos: Vector3, npc_pos: Vector3) -> Dictionary:
	# Animated boom (MissionController rotates boom_pivot.rotation.x to -82
	# degrees) spanning +Z from the hinge, plus the waving commander NPC.
	var boom_pivot := Node3D.new()
	boom_pivot.position = pivot_pos
	group.add_child(boom_pivot)
	for bi in 6:
		var bm := StandardMaterial3D.new()
		bm.albedo_color = Color(0.92, 0.16, 0.14) if (bi % 2 == 0) else Color(0.96, 0.96, 0.96)
		var seg := _box(Vector3(0.14, 0.14, 1.65), bm)
		seg.position = Vector3(0.0, 0.0, 0.85 + float(bi) * 1.65)
		boom_pivot.add_child(seg)
	var cmd_npc := _build_commander_npc()
	cmd_npc.position = npc_pos
	group.add_child(cmd_npc)
	return {"boom_pivot": boom_pivot, "cmd_npc": cmd_npc}

static func _build_po2_perimeter(group: Node3D, physics: Node, mat_po2: Material, mat_conc: Material, mat_dark: Material, mat_rust: Material) -> void:
	# West wall (X=-1442.0, Z=-35..37), North wall (Z=-35, X=-1442.0..-1370.0), South wall (Z=37, X=-1442.0..-1370.0), East wall (X=-1370.0 with KPP gate gap Z=-4.8..5.6)
	var span_len := 4.5
	# West wall
	for i in 16:
		var zc := -35.0 + (float(i) + 0.5) * span_len
		var seg := _box(Vector3(0.32, 3.0, span_len - 0.25), mat_po2)
		seg.position = Vector3(-1442.0, 1.5, zc)
		group.add_child(seg)
		var post := _box(Vector3(0.42, 3.25, 0.42), mat_conc)
		post.position = Vector3(-1442.0, 1.62, -35.0 + float(i) * span_len)
		group.add_child(post)
	var wire_w := _box(Vector3(0.28, 0.35, 72.0), mat_dark, false); wire_w.position = Vector3(-1442.0, 3.22, 1.0); group.add_child(wire_w)
	physics.register_box(-1442.0, 1.0, 0.5, 36.2)

	# North & South walls
	for wz in [-35.0, 37.0]:
		for i in 16:
			var xc := -1442.0 + (float(i) + 0.5) * span_len
			if wz > 0.0 and i == 11:
				var gate := _box(Vector3(span_len - 0.2, 2.8, 0.22), mat_rust)
				gate.position = Vector3(xc, 1.4, wz)
				group.add_child(gate)
			else:
				var seg := _box(Vector3(span_len - 0.25, 3.0, 0.32), mat_po2)
				seg.position = Vector3(xc, 1.5, wz)
				group.add_child(seg)
			var post := _box(Vector3(0.42, 3.25, 0.42), mat_conc)
			post.position = Vector3(-1442.0 + float(i) * span_len, 1.62, wz)
			group.add_child(post)
		var wire_ns := _box(Vector3(72.0, 0.35, 0.28), mat_dark, false); wire_ns.position = Vector3(-1406.0, 3.22, wz); group.add_child(wire_ns)
		physics.register_box(-1406.0, wz, 36.2, 0.5)

	# East wall North section (Z=-35..-5) & South section (Z=5.5..37)
	for es in [[-35.0, 6, 4.9], [5.8, 7, 4.45]]:
		var start_z: float = float(es[0])
		var count: int = int(es[1])
		var step: float = float(es[2])
		for i in count:
			var zc := start_z + (float(i) + 0.5) * step
			var seg := _box(Vector3(0.32, 3.0, step - 0.24), mat_po2)
			seg.position = Vector3(-1370.0, 1.5, zc)
			group.add_child(seg)
			var post := _box(Vector3(0.42, 3.25, 0.42), mat_conc)
			post.position = Vector3(-1370.0, 1.62, start_z + float(i) * step)
			group.add_child(post)
		var mid_z := start_z + float(count) * step * 0.5
		var wire_e := _box(Vector3(0.28, 0.35, float(count) * step), mat_dark, false); wire_e.position = Vector3(-1370.0, 3.22, mid_z); group.add_child(wire_e)
		physics.register_box(-1370.0, mid_z, 0.5, float(count) * step * 0.5)

static func _build_watchtower(group: Node3D, physics: Node, pos: Vector3, mat_wood: Material, mat_dark: Material, mat_win: Material, mat_roof: Material, mat_glow: Material) -> void:
	var n := Node3D.new()
	n.position = pos
	group.add_child(n)
	for lx in [-1.15, 1.15]:
		for lz in [-1.15, 1.15]:
			var leg := _box(Vector3(0.20, 4.8, 0.20), mat_wood)
			leg.position = Vector3(lx, 2.4, lz)
			n.add_child(leg)
	for by in [1.4, 3.2]:
		for sz in [-1.15, 1.15]:
			var hbar := _box(Vector3(2.3, 0.14, 0.14), mat_wood); hbar.position = Vector3(0.0, by, sz); n.add_child(hbar)
			var xb := _box(Vector3(2.7, 0.12, 0.12), mat_wood); xb.position = Vector3(0.0, by + 0.7, sz); xb.rotation_degrees.z = 36.0; n.add_child(xb)
		for sx in [-1.15, 1.15]:
			var sbar := _box(Vector3(0.14, 0.14, 2.3), mat_wood); sbar.position = Vector3(sx, by, 0.0); n.add_child(sbar)
	var deck := _box(Vector3(3.3, 0.24, 3.3), mat_wood); deck.position = Vector3(0.0, 4.8, 0.0); n.add_child(deck)
	for rpos in [[Vector3(0, 5.4, -1.55), Vector3(3.3, 0.12, 0.12)], [Vector3(0, 5.4, 1.55), Vector3(3.3, 0.12, 0.12)], [Vector3(-1.55, 5.4, 0), Vector3(0.12, 0.12, 3.3)], [Vector3(1.55, 5.4, 0), Vector3(0.12, 0.12, 3.3)]]:
		var rail := _box(rpos[1], mat_wood); rail.position = rpos[0]; n.add_child(rail)
	var cabin := _box(Vector3(2.2, 2.1, 2.2), mat_wood); cabin.position = Vector3(0.0, 5.95, 0.0); n.add_child(cabin)
	var win := _box(Vector3(2.26, 0.85, 1.65), mat_win); win.position = Vector3(0.0, 6.2, 0.0); n.add_child(win)
	var win2 := _box(Vector3(1.65, 0.85, 2.26), mat_win); win2.position = Vector3(0.0, 6.2, 0.0); n.add_child(win2)
	var roof_a := _box(Vector3(3.4, 0.24, 3.4), mat_roof); roof_a.position = Vector3(0.0, 7.12, 0.0); n.add_child(roof_a)
	var roof_b := _box(Vector3(2.1, 0.35, 2.1), mat_roof); roof_b.position = Vector3(0.0, 7.40, 0.0); n.add_child(roof_b)
	var spot := _box(Vector3(0.42, 0.36, 0.42), mat_glow, false); spot.position = Vector3(1.25, 6.85, 0.0); n.add_child(spot)
	var post_box := _box(Vector3(0.15, 0.15, 0.15), mat_dark); post_box.position = Vector3(0.0, 7.65, 0.0); n.add_child(post_box)
	physics.register_box(pos.x, pos.z, 1.6, 1.6)

static func _build_hq_building(group: Node3D, physics: Node, pos: Vector3, mat_brick: Material, mat_lintel: Material, mat_win: Material, mat_tar: Material, mat_rust: Material, mat_white: Material, mat_red: Material, mat_dark: Material) -> void:
	var n := Node3D.new()
	n.position = pos
	group.add_child(n)
	# Plinth + 3-story brick block + roof coping
	var plinth := _box(Vector3(17.2, 0.65, 11.4), mat_lintel); plinth.position = Vector3(0.0, 0.325, 0.0); n.add_child(plinth)
	var body := _box(Vector3(16.8, 9.2, 11.0), mat_brick); body.position = Vector3(0.0, 4.9, 0.0); n.add_child(body)
	var parapet := _box(Vector3(17.2, 0.42, 11.4), mat_lintel); parapet.position = Vector3(0.0, 9.68, 0.0); n.add_child(parapet)
	var roof := _box(Vector3(16.4, 0.18, 10.6), mat_tar, false); roof.position = Vector3(0.0, 9.85, 0.0); n.add_child(roof)
	# Penthouse + sat dish + red-white lattice mast
	var pent := _box(Vector3(4.2, 2.0, 3.6), mat_lintel); pent.position = Vector3(2.8, 10.8, -1.5); n.add_child(pent)
	var dish_m := CylinderMesh.new(); dish_m.top_radius = 1.05; dish_m.bottom_radius = 0.25; dish_m.height = 0.45
	var dish := MeshInstance3D.new(); dish.mesh = dish_m; dish.material_override = mat_white
	dish.position = Vector3(-0.4, 10.75, 1.5); dish.rotation_degrees = Vector3(-42.0, 25.0, 0.0)
	n.add_child(dish)
	_build_lattice_mast(n, Vector3(-4.2, 9.8, -1.8), 5.8, 0.85, mat_red, mat_white)

	# Windows: 3 floors x 6 columns front & back + 2 columns sides
	for fl in 3:
		var wy := 2.0 + float(fl) * 2.85
		for ci in 6:
			var wx := -6.2 + float(ci) * 2.48
			for sz in [-5.54, 5.54]:
				if fl == 0 and sz > 0.0 and (ci == 2 or ci == 3):
					continue
				var w := _box(Vector3(1.15, 1.45, 0.14), mat_win, false); w.position = Vector3(wx, wy, sz); n.add_child(w)
				var sill := _box(Vector3(1.32, 0.16, 0.24), mat_lintel, false); sill.position = Vector3(wx, wy - 0.78, sz); n.add_child(sill)
		for sx in [-8.44, 8.44]:
			for cz in [-2.6, 2.6]:
				var sw := _box(Vector3(0.14, 1.45, 1.15), mat_win, false); sw.position = Vector3(sx, wy, cz); n.add_child(sw)

	# Front entrance porch + canopy + steps
	var steps := _box(Vector3(4.2, 0.45, 2.0), mat_lintel); steps.position = Vector3(0.0, 0.22, 6.2); n.add_child(steps)
	var door := _box(Vector3(2.2, 2.5, 0.18), mat_dark, false); door.position = Vector3(0.0, 1.7, 5.55); n.add_child(door)
	var canopy := _box(Vector3(4.4, 0.28, 2.2), mat_lintel); canopy.position = Vector3(0.0, 3.2, 6.4); n.add_child(canopy)
	for px in [-1.8, 1.8]:
		var col := _box(Vector3(0.24, 2.7, 0.24), mat_lintel); col.position = Vector3(px, 1.75, 7.2); n.add_child(col)

	# Side external steel fire-escape staircase on West wall
	for fl in 3:
		var ly := 1.2 + float(fl) * 2.85
		var land := _box(Vector3(1.5, 0.15, 2.6), mat_rust); land.position = Vector3(-9.15, ly, 1.2); n.add_child(land)
		var flight := _box(Vector3(1.1, 0.14, 3.8), mat_rust); flight.position = Vector3(-9.15, ly + 1.35, -1.6); flight.rotation_degrees.x = -38.0; n.add_child(flight)
	var rail_post := _box(Vector3(0.12, 8.8, 0.12), mat_rust); rail_post.position = Vector3(-9.85, 4.4, 2.4); n.add_child(rail_post)

	physics.register_box(pos.x, pos.z, 8.7, 5.8)

static func _build_barracks_building(group: Node3D, physics: Node, pos: Vector3, mat_brick: Material, mat_lintel: Material, mat_win: Material, mat_tar: Material, mat_dark: Material) -> void:
	var n := Node3D.new()
	n.position = pos
	group.add_child(n)
	var plinth := _box(Vector3(15.6, 0.5, 9.4), mat_lintel); plinth.position = Vector3(0.0, 0.25, 0.0); n.add_child(plinth)
	var body := _box(Vector3(15.2, 6.2, 9.0), mat_brick); body.position = Vector3(0.0, 3.4, 0.0); n.add_child(body)
	var parapet := _box(Vector3(15.6, 0.36, 9.4), mat_lintel); parapet.position = Vector3(0.0, 6.62, 0.0); n.add_child(parapet)
	var roof := _box(Vector3(14.8, 0.16, 8.6), mat_tar, false); roof.position = Vector3(0.0, 6.76, 0.0); n.add_child(roof)
	for fl in 2:
		var wy := 1.85 + float(fl) * 2.75
		for ci in 5:
			var wx := -5.4 + float(ci) * 2.7
			for sz in [-4.54, 4.54]:
				if fl == 0 and sz > 0.0 and ci == 2:
					continue
				var w := _box(Vector3(1.15, 1.35, 0.14), mat_win, false); w.position = Vector3(wx, wy, sz); n.add_child(w)
				var sill := _box(Vector3(1.30, 0.14, 0.22), mat_lintel, false); sill.position = Vector3(wx, wy - 0.72, sz); n.add_child(sill)
		for sx in [-7.64, 7.64]:
			for cz in [-2.1, 2.1]:
				var sw := _box(Vector3(0.14, 1.35, 1.15), mat_win, false); sw.position = Vector3(sx, wy, cz); n.add_child(sw)
				var ssill := _box(Vector3(0.22, 0.14, 1.30), mat_lintel, false); ssill.position = Vector3(sx, wy - 0.72, cz); n.add_child(ssill)
	var door := _box(Vector3(1.9, 2.3, 0.16), mat_dark, false); door.position = Vector3(0.0, 1.5, 4.54); n.add_child(door)
	var porch := _box(Vector3(3.2, 0.24, 1.6), mat_lintel); porch.position = Vector3(0.0, 2.85, 5.2); n.add_child(porch)
	physics.register_box(pos.x, pos.z, 7.8, 4.7)

static func _build_hangar_complex(group: Node3D, physics: Node, pos: Vector3, mat_metal: Material, mat_dark: Material, mat_wood: Material, mat_olive: Material) -> void:
	# 3 adjacent open-front corrugated steel vehicle bays facing South (+Z) onto the parade ground
	var bay_w := 5.8
	var bay_d := 12.0
	var bay_h := 4.4
	for bi in 3:
		var bx := pos.x + float(bi - 1) * bay_w
		var n := Node3D.new()
		n.position = Vector3(bx, 0.0, pos.z)
		group.add_child(n)
		# Concrete slab floor + steel back wall + 2 steel side partitions + dark interior backing + pitched roof
		var floor_p := _box(Vector3(bay_w, 0.12, bay_d + 2.0), mat_dark, false); floor_p.position = Vector3(0.0, 0.05, 0.6); n.add_child(floor_p)
		var back_w := _box(Vector3(bay_w, bay_h, 0.35), mat_metal); back_w.position = Vector3(0.0, bay_h * 0.5, -bay_d * 0.5); n.add_child(back_w)
		for sx in [-bay_w * 0.5, bay_w * 0.5]:
			var side_w := _box(Vector3(0.28, bay_h, bay_d), mat_metal); side_w.position = Vector3(sx, bay_h * 0.5, 0.0); n.add_child(side_w)
		# Pitched corrugated roof slopes along X (ridge along Z)
		var roof_l := _box(Vector3(bay_w * 0.56, 0.18, bay_d + 0.8), mat_metal); roof_l.position = Vector3(-bay_w * 0.25, bay_h + 0.65, 0.0); roof_l.rotation_degrees.z = 24.0; n.add_child(roof_l)
		var roof_r := _box(Vector3(bay_w * 0.56, 0.18, bay_d + 0.8), mat_metal); roof_r.position = Vector3(bay_w * 0.25, bay_h + 0.65, 0.0); roof_r.rotation_degrees.z = -24.0; n.add_child(roof_r)
		var gable := _box(Vector3(bay_w - 0.3, 1.0, 0.24), mat_metal); gable.position = Vector3(0.0, bay_h + 0.3, -bay_d * 0.5); n.add_child(gable)

	# Parked vehicles inside & on ramps
	var ural := Ural4320Builder.build()
	var u_root: Node3D = ural["root"]
	u_root.position = Vector3(pos.x - bay_w, 0.08, pos.z + 2.5)
	u_root.rotation.y = PI # facing +Z out of bay
	group.add_child(u_root)

	var tigr := TigrBuilder.build("gun_support")
	var t_root: Node3D = tigr["root"]
	t_root.position = Vector3(pos.x, 0.08, pos.z + 2.8)
	t_root.rotation.y = PI
	group.add_child(t_root)

	# Bay 3: steel repair ramp + tracked tank hull sticking out cleanly
	for rx in [-1.15, 1.15]:
		var ramp := _box(Vector3(0.75, 0.45, 4.8), mat_dark); ramp.position = Vector3(pos.x + bay_w + rx, 0.25, pos.z + 5.8); ramp.rotation_degrees.x = 7.0; group.add_child(ramp)
	var abrams := T72Builder.build()
	var a_root: Node3D = abrams["root"]
	a_root.position = Vector3(pos.x + bay_w, 0.38, pos.z + 4.4)
	a_root.rotation.y = PI
	group.add_child(a_root)

	physics.register_box(pos.x, pos.z, bay_w * 1.5 + 0.2, bay_d * 0.5 + 0.5)
	_build_crate_and_drum_pile(group, Vector3(pos.x + bay_w * 1.5 + 2.6, 0.0, pos.z + 3.5), mat_wood, mat_olive, mat_dark)

static func _build_duty_house(group: Node3D, physics: Node, pos: Vector3, mat_brick: Material, mat_lintel: Material, mat_win: Material, mat_roof: Material) -> void:
	var n := Node3D.new(); n.position = pos; group.add_child(n)
	var body := _box(Vector3(8.0, 3.4, 10.6), mat_brick); body.position = Vector3(0.0, 1.7, 0.0); n.add_child(body)
	var roof_l := _box(Vector3(4.6, 0.18, 11.4), mat_roof); roof_l.position = Vector3(-2.0, 3.85, 0.0); roof_l.rotation_degrees.z = 22.0; n.add_child(roof_l)
	var roof_r := _box(Vector3(4.6, 0.18, 11.4), mat_roof); roof_r.position = Vector3(2.0, 3.85, 0.0); roof_r.rotation_degrees.z = -22.0; n.add_child(roof_r)
	var chim := _box(Vector3(0.7, 1.4, 0.7), mat_brick); chim.position = Vector3(-1.2, 4.6, -2.0); n.add_child(chim)
	for wz in [-3.4, -1.1, 1.2, 3.5]:
		var w := _box(Vector3(0.14, 1.2, 1.05), mat_win, false); w.position = Vector3(4.04, 1.85, wz); n.add_child(w)
		var sill := _box(Vector3(0.22, 0.14, 1.2), mat_lintel, false); sill.position = Vector3(4.04, 1.2, wz); n.add_child(sill)
	physics.register_box(pos.x, pos.z, 4.2, 5.4)

static func _build_rusty_shed(group: Node3D, physics: Node, pos: Vector3, sz: Vector3, mat_rust: Material, mat_wood: Material, mat_win: Material) -> void:
	var n := Node3D.new(); n.position = pos; group.add_child(n)
	var body := _box(sz, mat_rust); body.position = Vector3(0.0, sz.y * 0.5, 0.0); n.add_child(body)
	var r_f := _box(Vector3(sz.x + 0.6, 0.16, sz.z * 0.58), mat_rust); r_f.position = Vector3(0.0, sz.y + 0.5, -sz.z * 0.25); r_f.rotation_degrees.x = -20.0; n.add_child(r_f)
	var r_b := _box(Vector3(sz.x + 0.6, 0.16, sz.z * 0.58), mat_rust); r_b.position = Vector3(0.0, sz.y + 0.5, sz.z * 0.25); r_b.rotation_degrees.x = 20.0; n.add_child(r_b)
	for wx in [-sz.x * 0.3, 0.0, sz.x * 0.3]:
		var w := _box(Vector3(1.1, 0.85, 0.12), mat_win, false); w.position = Vector3(wx, sz.y * 0.58, -sz.z * 0.5 - 0.04); n.add_child(w)
	var door := _box(Vector3(1.8, 2.2, 0.12), mat_wood, false); door.position = Vector3(sz.x * 0.28, 1.1, -sz.z * 0.5 - 0.04); n.add_child(door)
	physics.register_box(pos.x, pos.z, sz.x * 0.5 + 0.2, sz.z * 0.5 + 0.2)

static func _build_fuel_and_comms_compound(group: Node3D, physics: Node, mat_silver: Material, mat_brick: Material, mat_rust: Material, mat_red: Material, mat_white: Material, mat_olive: Material, mat_roof_rust: Material, mat_wood: Material, mat_dark: Material) -> void:
	# 2 horizontal silver fuel cisterns on brick/steel cradles
	for fz in [22.5, 26.2]:
		var cyl := CylinderMesh.new(); cyl.top_radius = 1.45; cyl.bottom_radius = 1.45; cyl.height = 5.6
		var cmi := MeshInstance3D.new(); cmi.mesh = cyl; cmi.material_override = mat_silver
		cmi.rotation_degrees.z = 90.0; cmi.position = Vector3(-1411.0, 1.85, fz)
		group.add_child(cmi)
		for cx in [-1412.8, -1409.2]:
			var cradle := _box(Vector3(0.7, 0.9, 2.4), mat_brick); cradle.position = Vector3(cx, 0.45, fz); group.add_child(cradle)
	var pipe := _box(Vector3(0.3, 0.3, 4.4), mat_rust); pipe.position = Vector3(-1411.0, 3.4, 24.35); group.add_child(pipe)
	physics.register_box(-1411.0, 24.35, 3.2, 3.4)

	# Tall Red-and-White Lattice Radio/Radar Tower
	var t_pos := Vector3(-1402.5, 0.0, 19.5)
	_build_lattice_mast(group, t_pos, 13.5, 1.9, mat_red, mat_white)
	var dish := _box(Vector3(2.2, 1.6, 0.35), mat_dark); dish.position = t_pos + Vector3(0.0, 9.8, 1.1); dish.rotation_degrees.x = -18.0; group.add_child(dish)
	physics.register_box(t_pos.x, t_pos.z, 1.3, 1.3)

	# Olive steel shipping container + twin rusty warehouses along South fence
	var cont := _box(Vector3(6.0, 2.6, 2.5), mat_olive); cont.position = Vector3(-1399.0, 1.3, 25.5); group.add_child(cont)
	physics.register_box(-1399.0, 25.5, 3.1, 1.35)
	_build_rusty_shed(group, physics, Vector3(-1409.0, 0.0, 32.0), Vector3(8.5, 3.2, 5.2), mat_roof_rust, mat_wood, mat_dark)
	_build_rusty_shed(group, physics, Vector3(-1398.5, 0.0, 32.0), Vector3(8.5, 3.2, 5.2), mat_roof_rust, mat_wood, mat_dark)

static func _build_lattice_mast(parent: Node3D, base_pos: Vector3, height: float, base_w: float, mat_red: Material, mat_white: Material) -> void:
	var n := Node3D.new(); n.position = base_pos; parent.add_child(n)
	var tiers := 4
	var th := height / float(tiers)
	for ti in tiers:
		var y0 := float(ti) * th
		var r0 := lerpf(base_w * 0.5, base_w * 0.18, float(ti) / float(tiers))
		var r1 := lerpf(base_w * 0.5, base_w * 0.18, float(ti + 1) / float(tiers))
		var m_t: Material = mat_red if (ti % 2 == 0) else mat_white
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var post := _box(Vector3(0.11, th + 0.1, 0.11), m_t)
				post.position = Vector3(sx * (r0 + r1) * 0.5, y0 + th * 0.5, sz * (r0 + r1) * 0.5)
				n.add_child(post)
		var brace := _box(Vector3(r1 * 2.1, 0.10, r1 * 2.1), m_t); brace.position = Vector3(0.0, y0 + th, 0.0); n.add_child(brace)

static func _build_sandbag_revetment(group: Node3D, physics: Node, pos: Vector3, mat_sb: Material) -> void:
	for sp in [
		[Vector3(0.0, 0.55, 2.2), Vector3(4.6, 1.1, 0.85)],
		[Vector3(-2.1, 0.55, 0.0), Vector3(0.85, 1.1, 4.4)],
		[Vector3(2.1, 0.55, 0.0), Vector3(0.85, 1.1, 4.4)],
	]:
		var b := _box(sp[1], mat_sb); b.position = pos + sp[0]; group.add_child(b)
	physics.register_box(pos.x, pos.z, 2.5, 2.4)

static func _build_crate_and_drum_pile(group: Node3D, pos: Vector3, mat_wood: Material, mat_olive: Material, mat_dark: Material) -> void:
	for cp in [Vector3(0.0, 0.45, 0.0), Vector3(1.1, 0.45, 0.2), Vector3(0.5, 1.35, 0.1)]:
		var c := _box(Vector3(0.95, 0.9, 0.95), mat_wood); c.position = pos + cp; group.add_child(c)
	for di in 4:
		var drum := CylinderMesh.new(); drum.top_radius = 0.34; drum.bottom_radius = 0.34; drum.height = 0.95
		var dmi := MeshInstance3D.new(); dmi.mesh = drum; dmi.material_override = mat_olive
		dmi.position = pos + Vector3(-1.2 - float(di % 2) * 0.75, 0.48, -0.4 + float(di / 2) * 0.75)
		group.add_child(dmi)
	for ti in 3:
		var tire := CylinderMesh.new(); tire.top_radius = 0.52; tire.bottom_radius = 0.52; tire.height = 0.32
		var tmi := MeshInstance3D.new(); tmi.mesh = tire; tmi.material_override = mat_dark
		tmi.position = pos + Vector3(0.4, 0.18 + float(ti) * 0.32, 1.55)
		group.add_child(tmi)

static func _build_streetlamp(group: Node3D, pos: Vector3, mat_dark: Material, mat_glow: Material) -> void:
	var pole := _box(Vector3(0.14, 4.8, 0.14), mat_dark, false); pole.position = pos + Vector3(0.0, 2.4, 0.0); group.add_child(pole)
	var arm := _box(Vector3(0.12, 0.12, 1.3), mat_dark, false); arm.position = pos + Vector3(0.0, 4.8, 0.55); arm.rotation_degrees.x = -15.0; group.add_child(arm)
	var bulb := _box(Vector3(0.28, 0.12, 0.46), mat_glow, false); bulb.position = pos + Vector3(0.0, 4.92, 1.15); group.add_child(bulb)

static func _build_parade_formation(group: Node3D, origin: Vector3) -> void:
	var m_uni := StandardMaterial3D.new(); m_uni.albedo_color = Color(0.24, 0.30, 0.18)
	var m_skin := StandardMaterial3D.new(); m_skin.albedo_color = Color(0.84, 0.68, 0.55)
	var m_helm := StandardMaterial3D.new(); m_helm.albedo_color = Color(0.20, 0.25, 0.16)
	for row in 2:
		for col in 5:
			var sp := origin + Vector3(float(col) * 1.4, 0.0, float(row) * 1.35)
			var body := _box(Vector3(0.40, 1.25, 0.26), m_uni, false); body.position = sp + Vector3(0.0, 0.65, 0.0); group.add_child(body)
			var head := _box(Vector3(0.22, 0.26, 0.22), m_skin, false); head.position = sp + Vector3(0.0, 1.42, 0.0); group.add_child(head)
			var helm := _box(Vector3(0.26, 0.14, 0.26), m_helm, false); helm.position = sp + Vector3(0.0, 1.56, 0.0); group.add_child(helm)

static func _build_commander_npc() -> Node3D:
	var n := Node3D.new()
	var m_uni := StandardMaterial3D.new(); m_uni.albedo_color = Color(0.24, 0.30, 0.19)
	var m_skin := StandardMaterial3D.new(); m_skin.albedo_color = Color(0.84, 0.68, 0.55)
	var m_cap := StandardMaterial3D.new(); m_cap.albedo_color = Color(0.18, 0.22, 0.16)
	for lx in [-0.12, 0.12]:
		var leg := _box(Vector3(0.16, 0.76, 0.16), m_uni)
		leg.position = Vector3(lx, 0.38, 0.0)
		n.add_child(leg)
	var torso := _box(Vector3(0.44, 0.62, 0.26), m_uni)
	torso.position = Vector3(0.0, 1.08, 0.0)
	n.add_child(torso)
	var head := _box(Vector3(0.24, 0.26, 0.24), m_skin)
	head.position = Vector3(0.0, 1.54, 0.0)
	n.add_child(head)
	var cap := _box(Vector3(0.28, 0.10, 0.30), m_cap)
	cap.position = Vector3(0.0, 1.70, 0.02)
	n.add_child(cap)
	var arm_r := _box(Vector3(0.14, 0.54, 0.14), m_uni)
	arm_r.name = "WaveArm"
	arm_r.position = Vector3(0.32, 1.38, 0.0)
	arm_r.rotation_degrees.z = -135.0
	n.add_child(arm_r)
	return n

static func _build_outpost_stages(root: Node3D, mat_wood: Material, mat_metal: Material, mat_conc: Material, mat_dark: Material) -> Array[Node3D]:
	var mat_sand := ProceduralTextures.make_material("sandbag_wall", Color.WHITE, 0.9)
	var mat_tent := ProceduralTextures.make_material("ural_tarp", Color.WHITE, 0.9)
	var mat_flag := StandardMaterial3D.new(); mat_flag.albedo_color = Color(0.88, 0.18, 0.16)

	var s1 := Node3D.new(); s1.visible = false; root.add_child(s1)
	for pos in [Vector3(-4.0, 0.45, -3.5), Vector3(0.0, 0.45, -3.5), Vector3(4.0, 0.45, -3.5), Vector3(-4.0, 0.45, 3.5), Vector3(4.0, 0.45, 3.5)]:
		var sb := _box(Vector3(2.8, 0.9, 0.8), mat_sand)
		sb.position = pos
		s1.add_child(sb)

	var s2 := Node3D.new(); s2.visible = false; root.add_child(s2)
	for gx in [-6.5, 6.5]:
		var gabion := _box(Vector3(1.5, 1.8, 5.2), mat_sand)
		gabion.position = Vector3(gx, 0.9, 0.0)
		s2.add_child(gabion)
	var crates := _box(Vector3(1.6, 1.0, 1.6), mat_wood)
	crates.position = Vector3(-3.2, 0.5, 1.8)
	s2.add_child(crates)

	var s3 := Node3D.new(); s3.visible = false; root.add_child(s3)
	var tent := _box(Vector3(5.2, 2.4, 3.8), mat_tent)
	tent.position = Vector3(0.0, 1.2, 1.2)
	s3.add_child(tent)
	var mast := _box(Vector3(0.16, 5.5, 0.16), mat_dark)
	mast.position = Vector3(4.2, 2.75, -1.8)
	s3.add_child(mast)
	var lamp := _box(Vector3(0.6, 0.4, 0.4), mat_metal)
	lamp.position = Vector3(4.2, 5.5, -1.8)
	s3.add_child(lamp)

	var s4 := Node3D.new(); s4.visible = false; root.add_child(s4)
	var bunker := _box(Vector3(2.6, 1.6, 2.6), mat_conc)
	bunker.position = Vector3(0.0, 0.8, -3.2)
	s4.add_child(bunker)
	var gun := _box(Vector3(0.15, 0.15, 1.5), mat_dark)
	gun.position = Vector3(0.0, 1.45, -4.4)
	s4.add_child(gun)
	var flagpole := _box(Vector3(0.1, 4.6, 0.1), mat_dark)
	flagpole.position = Vector3(-4.2, 2.3, -2.5)
	s4.add_child(flagpole)
	var flag := _box(Vector3(1.6, 0.9, 0.06), mat_flag)
	flag.position = Vector3(-3.4, 4.1, -2.5)
	s4.add_child(flag)

	return [s1, s2, s3, s4]

static func _build_repair_pad(group: Node3D, pos: Vector3, mat_concrete: Material, mat_dark: Material) -> void:
	var pad := _box(Vector3(7.6, 0.08, 6.2), mat_concrete, false)
	pad.position = pos + Vector3(0.0, 0.03, 0.0)
	group.add_child(pad)
	var m_stripe := StandardMaterial3D.new()
	m_stripe.albedo_color = Color(0.95, 0.72, 0.14)
	m_stripe.roughness = 0.65
	var m_cross := StandardMaterial3D.new()
	m_cross.albedo_color = Color(0.22, 0.82, 0.34)
	m_cross.emission_enabled = true
	m_cross.emission = Color(0.18, 0.72, 0.28)
	m_cross.emission_energy_multiplier = 0.65
	for sx in [-3.6, 3.6]:
		var edge := _box(Vector3(0.28, 0.10, 6.2), m_stripe, false)
		edge.position = pos + Vector3(sx, 0.04, 0.0)
		group.add_child(edge)
	for cross_sz in [Vector3(2.4, 0.11, 0.65), Vector3(0.65, 0.11, 2.4)]:
		var cr := _box(cross_sz, m_cross, false)
		cr.position = pos + Vector3(0.0, 0.05, 0.0)
		group.add_child(cr)
	var sign_post := _box(Vector3(0.14, 2.8, 0.14), mat_dark, false)
	sign_post.position = pos + Vector3(-3.5, 1.4, -2.8)
	group.add_child(sign_post)
	var sign_board := _box(Vector3(1.5, 0.65, 0.14), m_cross, false)
	sign_board.position = pos + Vector3(-3.5, 2.6, -2.8)
	group.add_child(sign_board)

static func _build_base_upgrade_visuals(group: Node3D, mat_wood: Material, mat_olive: Material, mat_metal: Material, mat_dark: Material, mat_red: Material, mat_white: Material, mat_silver: Material, positions: Dictionary = {}) -> Dictionary:
	# Armory: reinforced ammo depot stack near helipad & KPP lane
	var armory := Node3D.new()
	armory.name = "Upgrade_Armory"
	armory.position = positions.get("armory", Vector3(-1379.0, 0.0, 8.0))
	armory.visible = false
	group.add_child(armory)
	var a_slab := _box(Vector3(5.2, 0.18, 3.8), mat_dark, false)
	a_slab.position = Vector3(0.0, 0.09, 0.0)
	armory.add_child(a_slab)
	var a_cont := _box(Vector3(3.8, 2.2, 2.2), mat_olive)
	a_cont.position = Vector3(-0.3, 1.2, -0.4)
	armory.add_child(a_cont)
	for cx in [-1.6, -0.5, 0.6, 1.7]:
		var cr := _box(Vector3(0.85, 0.72, 0.85), mat_wood)
		cr.position = Vector3(cx, 0.54, 1.25)
		armory.add_child(cr)

	# Repair bay: steel gantry arch & tool cabinet right over the repair pad
	var repair_bay := Node3D.new()
	repair_bay.name = "Upgrade_RepairBay"
	repair_bay.position = positions.get("repair_bay", Vector3(-1386.0, 0.0, 12.0))
	repair_bay.visible = false
	group.add_child(repair_bay)
	for gx in [-3.4, 3.4]:
		for gz in [-2.6, 2.6]:
			var post := _box(Vector3(0.28, 4.4, 0.28), mat_dark)
			post.position = Vector3(gx, 2.2, gz)
			repair_bay.add_child(post)
	var beam_l := _box(Vector3(0.32, 0.36, 5.5), mat_red)
	beam_l.position = Vector3(-3.4, 4.35, 0.0)
	repair_bay.add_child(beam_l)
	var beam_r := _box(Vector3(0.32, 0.36, 5.5), mat_red)
	beam_r.position = Vector3(3.4, 4.35, 0.0)
	repair_bay.add_child(beam_r)
	var canopy := _box(Vector3(7.4, 0.22, 5.8), mat_metal)
	canopy.position = Vector3(0.0, 4.65, 0.0)
	repair_bay.add_child(canopy)

	# Comms HQ: secondary radar dish & red-white relay tower next to HQ
	var comms_hq := Node3D.new()
	comms_hq.name = "Upgrade_CommsHQ"
	comms_hq.position = positions.get("comms_hq", Vector3(-1412.5, 0.0, -15.5))
	comms_hq.visible = false
	group.add_child(comms_hq)
	_build_lattice_mast(comms_hq, Vector3.ZERO, 9.6, 1.4, mat_red, mat_white)
	var dish_m := CylinderMesh.new()
	dish_m.top_radius = 1.25; dish_m.bottom_radius = 0.28; dish_m.height = 0.42
	var dish := MeshInstance3D.new()
	dish.mesh = dish_m; dish.material_override = mat_silver
	dish.position = Vector3(0.0, 10.1, 0.3)
	dish.rotation_degrees = Vector3(-35.0, 40.0, 0.0)
	comms_hq.add_child(dish)

	# Barracks expansion: extra green field tent module beside parade ground
	var barracks := Node3D.new()
	barracks.name = "Upgrade_Barracks"
	barracks.position = positions.get("barracks", Vector3(-1416.5, 0.0, 6.5))
	barracks.visible = false
	group.add_child(barracks)
	var tent := _box(Vector3(6.4, 2.5, 4.2), mat_olive)
	tent.position = Vector3(0.0, 1.25, 0.0)
	barracks.add_child(tent)
	var tent_top := _box(Vector3(6.8, 0.22, 4.6), mat_metal)
	tent_top.position = Vector3(0.0, 2.6, 0.0)
	barracks.add_child(tent_top)

	return {
		"armory": armory,
		"repair_bay": repair_bay,
		"comms_hq": comms_hq,
		"barracks": barracks,
	}

static func _box(sz: Vector3, mat: Material, shadow: bool = true) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = sz
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static var _house_vcol_mat: StandardMaterial3D = null

static func _house_material() -> StandardMaterial3D:
	# House GLBs are vertex-coloured with a white metallic "car" material;
	# under sun + RESTAND grade the walls/roofs blew out to white. Multiply
	# the vertex colours by a warm tint and kill the metallic specular.
	if _house_vcol_mat == null:
		_house_vcol_mat = StandardMaterial3D.new()
		_house_vcol_mat.vertex_color_use_as_albedo = true
		_house_vcol_mat.albedo_color = Color(0.72, 0.66, 0.59)
		_house_vcol_mat.roughness = 0.95
		_house_vcol_mat.metallic = 0.0
	return _house_vcol_mat

static func _place_house_model(group: Node3D, physics: Node, file: String, pos: Vector3, yaw: float, scale_v: float = 1.0) -> void:
	var scene: PackedScene = load("res://models/houses/%s.glb" % file)
	if scene == null:
		return
	var inst: Node3D = scene.instantiate()
	inst.position = pos
	inst.rotation.y = yaw
	inst.scale = Vector3(scale_v, scale_v, scale_v)
	group.add_child(inst)
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = _house_material()
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		(mi as MeshInstance3D).visibility_range_end = 320.0
	physics.register_box(pos.x, pos.z, 4.2 * scale_v, 3.8 * scale_v, 6.0)

static func _build_stary_sobor(group: Node3D, physics: Node, mat_dirt: Material) -> void:
	# Village "Stary Sobor" south of the highway at x=-700: muddy dirt
	# road from the turnoff, 13 houses from the supplied models, a Dixi
	# shop, roadside building and the optimised village scene behind.
	var mud_mat := StandardMaterial3D.new()
	mud_mat.albedo_texture = load("res://textures/mud_0.jpg")
	mud_mat.uv1_scale = Vector3(2.0, 24.0, 1.0)
	mud_mat.roughness = 0.62
	var dirt := _box(Vector3(7.0, 0.05, 96.0), mud_mat, false)
	dirt.position = Vector3(-700.0, 0.03, -56.0)
	group.add_child(dirt)
	var mud_mat2 := StandardMaterial3D.new()
	mud_mat2.albedo_texture = load("res://textures/mud_0.jpg")
	mud_mat2.uv1_scale = Vector3(24.0, 2.0, 1.0)
	mud_mat2.roughness = 0.62
	var street := _box(Vector3(96.0, 0.05, 6.5), mud_mat2, false)
	street.position = Vector3(-700.0, 0.03, -96.0)
	group.add_child(street)
	for px in [-702.2, -697.8]:
		var rut := _box(Vector3(0.9, 0.02, 96.0), ProceduralTextures.make_material("dirt", Color(0.32, 0.26, 0.20), 0.95, 0.0, Vector2(1.0, 18.0)), false)
		rut.position = Vector3(px, 0.065, -56.0)
		group.add_child(rut)
	var models := ["house_old1", "house_old2", "house_old3", "house_country"]
	var spots := [
		[-728.0, -84.0, 0.0], [-714.0, -84.0, 0.06], [-686.0, -84.0, -0.05], [-672.0, -84.0, 0.0],
		[-728.0, -108.0, PI], [-714.0, -108.0, PI + 0.05], [-686.0, -108.0, PI - 0.04], [-672.0, -108.0, PI],
		[-712.0, -52.0, PI * 0.5], [-712.0, -68.0, PI * 0.5], [-688.0, -60.0, -PI * 0.5], [-688.0, -76.0, -PI * 0.5],
		[-700.0, -122.0, 0.0], [-742.0, -84.0, 0.04], [-658.0, -84.0, -0.03],
		[-742.0, -108.0, PI], [-658.0, -108.0, PI + 0.04], [-714.0, -122.0, 0.05],
		[-686.0, -122.0, -0.04], [-728.0, -122.0, 0.0], [-672.0, -122.0, 0.03],
		[-712.0, -36.0, PI * 0.5], [-688.0, -44.0, -PI * 0.5],
	]
	for i in spots.size():
		var sp: Array = spots[i]
		_place_house_model(group, physics, models[i % models.size()], Vector3(sp[0], 0.0, sp[1]), float(sp[2]), 1.15)
	_place_house_model(group, physics, "dixi", Vector3(-700.0, 0.0, -84.0), 0.0, 0.85)
	_place_house_model(group, physics, "roadside", Vector3(-688.0, 0.0, -34.0), -PI * 0.5, 1.1)
	# Optimised whole-village scene as backdrop further south
	var vscene: PackedScene = load("res://models/houses/village_scene.glb")
	if vscene != null:
		var vinst: Node3D = vscene.instantiate()
		vinst.position = Vector3(-660.0, -1.5, -235.0)
		vinst.rotation.y = PI * 0.5
		vinst.scale = Vector3(0.55, 0.8, 0.55)
		group.add_child(vinst)
		for mi in vinst.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).material_override = _house_material()
			(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			(mi as MeshInstance3D).visibility_range_end = 420.0
	for ci in 6:
		_build_corpse(group, Vector3(-706.0 + ci * 3.1, 0.0, -88.0 + (ci % 3) * 5.0), ci * 1.1, ci % 12)


static func _scatter_grass(group: Node3D) -> void:
	# Cross-quad grass tufts from the supplied models' blade textures:
	# highway shoulders, village yards, fields and city edges.
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	for variant in 2:
		var quad := QuadMesh.new()
		quad.size = Vector2(1.15, 0.72)
		quad.center_offset = Vector3(0, 0.34, 0)
		var mat := ShaderMaterial.new()
		mat.shader = load("res://shaders/wind_grass.gdshader")
		mat.set_shader_parameter("albedo_tex", load("res://textures/grass_blades.png" if variant == 0 else "res://textures/grass_blades2.png"))
		wind_mats.append(mat)
		quad.material = mat
		var spots: Array[Vector3] = []
		for i in 1500:
			var zone := rng.randf()
			var pos := Vector3.ZERO
			if zone < 0.45: # highway shoulders along the long run
				pos = Vector3(rng.randf_range(-1370.0, -150.0), 0.0, (10.5 + rng.randf_range(0.0, 16.0)) * (1.0 if rng.randf() < 0.5 else -1.0))
			elif zone < 0.75: # Stary Sobor yards and dirt road edges
				pos = Vector3(rng.randf_range(-748.0, -652.0), 0.0, rng.randf_range(-128.0, -18.0))
				if absf(pos.x + 700.0) < 4.5 or absf(pos.z + 96.0) < 4.0:
					pos.x += 9.0
			else: # fields / Mashgorodok and city fringes
				pos = Vector3(rng.randf_range(-380.0, 130.0), 0.0, rng.randf_range(14.0, 90.0) * (1.0 if rng.randf() < 0.5 else -1.0))
			if not _in_oldtown(pos.x, pos.z):
				spots.append(pos)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = quad
		mm.instance_count = spots.size() * 2
		for i in spots.size():
			var sc := rng.randf_range(0.75, 1.5)
			var yaw := rng.randf() * PI
			mm.set_instance_transform(i * 2, Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(sc, sc, sc)), spots[i]))
			mm.set_instance_transform(i * 2 + 1, Transform3D(Basis(Vector3.UP, yaw + PI * 0.5).scaled(Vector3(sc, sc, sc)), spots[i]))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.custom_aabb = AABB(Vector3(-1450.0, -1.0, -160.0), Vector3(1650.0, 4.0, 320.0))
		group.add_child(mmi)


static func _scatter_trees(group: Node3D, physics: Node) -> void:
	# Supplied tree models with wind-sway shader (branches move more
	# than the trunk) and trunk collision.
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	var tree_mat := ShaderMaterial.new()
	tree_mat.shader = load("res://shaders/wind_tree.gdshader")
	wind_mats.append(tree_mat)
	var files := ["tree1", "tree2", "poplar"]
	var spots: Array[Vector3] = []
	for i in 210:
		var zone := rng.randf()
		var pos := Vector3.ZERO
		if zone < 0.45:
			pos = Vector3(rng.randf_range(-1370.0, -160.0), 0.0, rng.randf_range(14.0, 46.0) * (1.0 if rng.randf() < 0.5 else -1.0))
		elif zone < 0.72:
			pos = Vector3(rng.randf_range(-752.0, -648.0), 0.0, rng.randf_range(-132.0, -20.0))
			if absf(pos.x + 700.0) < 6.0 or absf(pos.z + 96.0) < 5.5:
				pos.x += 14.0
		else:
			pos = Vector3(rng.randf_range(-370.0, 135.0), 0.0, rng.randf_range(16.0, 80.0) * (1.0 if rng.randf() < 0.5 else -1.0))
		if not _in_oldtown(pos.x, pos.z):
			spots.append(pos)
	for i in spots.size():
		var scene: PackedScene = load("res://models/props/%s.glb" % files[i % 3])
		var inst: Node3D = scene.instantiate()
		inst.position = spots[i]
		inst.rotation.y = rng.randf() * TAU
		var sc := rng.randf_range(0.85, 1.3)
		inst.scale = Vector3(sc, sc, sc)
		group.add_child(inst)
		for mi in inst.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).set_surface_override_material(0, tree_mat)
			(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			(mi as MeshInstance3D).visibility_range_end = 260.0
		physics.register_box(spots[i].x, spots[i].z, 0.38, 0.38, 9.0)

static func update_wind(wind: Vector3, strength: float, player_pos: Vector3) -> void:
	var dir := Vector2(wind.x, wind.z)
	if dir.length() > 0.01:
		dir = dir.normalized()
	for m in wind_mats:
		(m as ShaderMaterial).set_shader_parameter("wind_dir", dir)
		(m as ShaderMaterial).set_shader_parameter("wind_strength", clampf(strength, 0.05, 1.0))
		(m as ShaderMaterial).set_shader_parameter("player_pos", player_pos)


static func _place_road_signs(group: Node3D) -> void:
	var signs := [
		[Vector3(-1366, 0, -11), "ВОЕННАЯ БАЗА"],
		[Vector3(-686, 0, -11), "СТАРЫЙ СОБОР"],
		[Vector3(-714, 0, -11), "СТАРЫЙ ГОРОД"],
		[Vector3(-356, 0, -11), "МАШГОРОДОК"],
		[Vector3(-150, 0, -11), "МИАСС"],
	]
	for spec in signs:
		var scene: PackedScene = load("res://models/props/road_sign.glb")
		var inst: Node3D = scene.instantiate()
		inst.position = spec[0]
		inst.rotation.y = PI * 0.5
		inst.scale = Vector3(1.6, 1.6, 1.6)
		group.add_child(inst)
		var label := Label3D.new()
		label.text = spec[1]
		label.font_size = 96
		label.pixel_size = 0.0038
		label.modulate = Color(0.05, 0.07, 0.10, 1.0)
		label.outline_size = 0
		label.no_depth_test = false
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.position = (spec[0] as Vector3) + Vector3(0, 2.55, 0.22)
		var plate := MeshInstance3D.new()
		var pb := BoxMesh.new()
		pb.size = Vector3(3.4, 0.72, 0.06)
		plate.mesh = pb
		var pm := StandardMaterial3D.new()
		pm.albedo_color = Color(0.93, 0.93, 0.90)
		pm.roughness = 0.6
		plate.material_override = pm
		plate.position = (spec[0] as Vector3) + Vector3(0, 2.55, 0.10)
		group.add_child(plate)
		group.add_child(label)

static func _build_guardrails(group: Node3D, physics: Node, x0: float, x1: float, z: float, gap0: float, gap1: float) -> void:
	# Visible galvanised W-beam on posts with red reflectors, built as
	# MultiMeshes; every 4.34 m segment is breakable under the BTR.
	var beam_mesh := BoxMesh.new()
	beam_mesh.size = Vector3(4.34, 0.34, 0.09)
	var beam_mat := StandardMaterial3D.new()
	beam_mat.albedo_color = Color(0.78, 0.82, 0.86)
	beam_mat.metallic = 0.72
	beam_mat.roughness = 0.34
	beam_mesh.material = beam_mat
	var post_mesh := BoxMesh.new()
	post_mesh.size = Vector3(0.14, 0.78, 0.14)
	var post_mat := StandardMaterial3D.new()
	post_mat.albedo_color = Color(0.45, 0.47, 0.50)
	post_mat.metallic = 0.5
	post_mat.roughness = 0.5
	post_mesh.material = post_mat
	var refl_mesh := BoxMesh.new()
	refl_mesh.size = Vector3(0.22, 0.12, 0.05)
	var refl_mat := StandardMaterial3D.new()
	refl_mat.albedo_color = Color(0.9, 0.12, 0.10)
	refl_mat.emission_enabled = true
	refl_mat.emission = Color(0.9, 0.1, 0.08)
	refl_mat.emission_energy_multiplier = 0.7
	refl_mesh.material = refl_mat
	var spots: Array[float] = []
	var x := x0
	while x < x1:
		if gap1 <= gap0 or x < gap0 or x > gap1:
			spots.append(x)
		x += 4.34
	var mmis: Array = []
	for spec in [[beam_mesh, 0.72], [post_mesh, 0.39], [refl_mesh, 0.72]]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = spec[0]
		mm.instance_count = spots.size()
		for i in spots.size():
			mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(spots[i], spec[1], z)))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		mmi.custom_aabb = AABB(Vector3(-1500.0, -2.0, -40.0), Vector3(1700.0, 8.0, 80.0))
		group.add_child(mmi)
		mmis.append(mmi)
	for i in spots.size():
		var box_id: int = physics.register_breakable_box(spots[i], z, 2.17, 0.28, 1.0)
		_guard_segments.append({"x": spots[i], "z": z, "mmis": mmis, "idx": i, "box": box_id, "broken": false, "physics": physics})

static func break_guardrails_near(pos: Vector3, speed: float) -> int:
	var broken := 0
	for seg in _guard_segments:
		if bool(seg["broken"]):
			continue
		var dx := pos.x - float(seg["x"])
		var dz := pos.z - float(seg["z"])
		if dx * dx < 30.0 and dz * dz < 13.0: # BTR weight breaks it before collision stops the hull
			seg["broken"] = true
			broken += 1
			var hide := Transform3D(Basis(Vector3.RIGHT, 1.35).scaled(Vector3(1, 1, 1)), Vector3(seg["x"], 0.10, seg["z"] + (1.2 if seg["z"] > 0.0 else -1.2)))
			for mmi in seg["mmis"]:
				(mmi as MultiMeshInstance3D).multimesh.set_instance_transform(int(seg["idx"]), hide)
			(seg["physics"] as Node).break_box(int(seg["box"]))
	return broken

static func _build_village_house(group: Node3D, physics: Node, pos: Vector3, yaw: float, seed_i: int) -> void:
	var house := Node3D.new()
	house.position = pos
	house.rotation.y = yaw
	group.add_child(house)
	var wall_cols := [Color(0.72, 0.62, 0.48), Color(0.62, 0.58, 0.52), Color(0.55, 0.62, 0.55), Color(0.70, 0.55, 0.42)]
	var mat_wall := ProceduralTextures.make_material("wood_log", wall_cols[seed_i % wall_cols.size()], 0.9)
	var mat_roof := ProceduralTextures.make_material("roof_rust" if seed_i % 2 == 0 else "roof_slate", Color.WHITE, 0.85)
	if _voxels != null:
		_voxels.register_building(pos.x, pos.z, 7.5, 3.4, 6.0, wall_cols[seed_i % wall_cols.size()], yaw, "wood")
	else:
		var body := _box(Vector3(7.5, 3.4, 6.0), mat_wall)
		body.position = Vector3(0.0, 1.7, 0.0)
		house.add_child(body)
	for side in [-1.0, 1.0]:
		var slope := _box(Vector3(8.3, 0.18, 3.9), mat_roof)
		slope.position = Vector3(0.0, 4.35, side * 1.55)
		slope.rotation.x = side * 0.62
		house.add_child(slope)
	var mat_win2 := StandardMaterial3D.new()
	mat_win2.albedo_color = Color(0.08, 0.10, 0.13)
	mat_win2.roughness = 0.3
	for wx in [-2.4, 0.0, 2.4]:
		var win := _box(Vector3(1.1, 1.3, 0.12), mat_win2, false)
		win.position = Vector3(wx, 1.9, -3.04)
		house.add_child(win)
	var door := _box(Vector3(1.0, 2.1, 0.12), mat_wall, false)
	door.position = Vector3(1.2, 1.05, 3.04)
	house.add_child(door)
	var chimney := _box(Vector3(0.6, 1.6, 0.6), ProceduralTextures.make_material("brick_red", Color.WHITE, 0.9))
	chimney.position = Vector3(-2.2, 5.2, 0.0)
	house.add_child(chimney)
	physics.register_box(pos.x, pos.z, 4.0, 3.3, 5.0)

static func _build_corpse(group: Node3D, pos: Vector3, yaw: float, variant: int) -> void:
	var scene: PackedScene = load("res://models/zombies/lod_%d.glb" % variant)
	var inst: Node3D = scene.instantiate()
	var holder := Node3D.new()
	holder.position = pos + Vector3(0.0, 0.22, 0.0)
	holder.rotation.y = yaw
	inst.rotation.x = -PI * 0.5
	inst.scale = Vector3(0.84, 0.84, 0.84)
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var m := (mi as MeshInstance3D).get_surface_override_material(0)
		if m == null and (mi as MeshInstance3D).mesh != null:
			m = (mi as MeshInstance3D).mesh.surface_get_material(0)
		if m is StandardMaterial3D:
			var dup := (m as StandardMaterial3D).duplicate() as StandardMaterial3D
			dup.cull_mode = BaseMaterial3D.CULL_DISABLED
			(mi as MeshInstance3D).set_surface_override_material(0, dup)
	holder.add_child(inst)
	group.add_child(holder)
	var mat_blood := StandardMaterial3D.new()
	mat_blood.albedo_texture = ProceduralTextures.get_texture("blood_splatter")
	mat_blood.albedo_color = Color(0.66, 0.08, 0.08, 0.9)
	mat_blood.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_blood.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var pool := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(2.4, 1.6)
	pool.mesh = pm
	pool.material_override = mat_blood
	pool.position = pos + Vector3(0.0, 0.07, 0.0)
	pool.rotation.y = yaw
	group.add_child(pool)


static func _build_ural_ridge(group: Node3D) -> void:
	# Ural ridge backdrop: rocky forested ranges north and south.
	var rng := RandomNumberGenerator.new()
	rng.seed = 1917
	var rock_mat := StandardMaterial3D.new()
	rock_mat.albedo_color = Color(0.36, 0.38, 0.36)
	rock_mat.roughness = 0.95
	var forest_mat := StandardMaterial3D.new()
	forest_mat.albedo_color = Color(0.16, 0.26, 0.15)
	forest_mat.roughness = 0.95
	for side in [-1.0, 1.0]:
		for i in 46:
			var x := -1500.0 + i * 38.0 + rng.randf_range(-9.0, 9.0)
			var h := rng.randf_range(26.0, 58.0)
			var peak := MeshInstance3D.new()
			var cone := CylinderMesh.new()
			cone.top_radius = rng.randf_range(2.0, 7.0)
			cone.bottom_radius = rng.randf_range(34.0, 58.0)
			cone.height = h
			cone.radial_segments = 7
			peak.mesh = cone
			peak.material_override = rock_mat if i % 3 == 0 else forest_mat
			peak.position = Vector3(x, h * 0.5 - 2.0, side * rng.randf_range(185.0, 235.0))
			if _in_oldtown(peak.position.x, peak.position.z):
				continue
			peak.rotation.y = rng.randf() * TAU
			peak.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			group.add_child(peak)
		# rocky outcrops nearer the road
		for i in 26:
			var rock := MeshInstance3D.new()
			var bm := BoxMesh.new()
			var sc := rng.randf_range(1.2, 3.6)
			bm.size = Vector3(sc, sc * 0.62, sc * 0.8)
			rock.mesh = bm
			rock.material_override = rock_mat
			rock.position = Vector3(rng.randf_range(-1420.0, 80.0), sc * 0.24, side * rng.randf_range(46.0, 120.0))
			if _in_oldtown(rock.position.x, rock.position.z):
				continue
			rock.rotation = Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, rng.randf_range(-0.3, 0.3))
			group.add_child(rock)


static func _build_roadside_houses(group: Node3D, physics: Node, effects: Node) -> void:
	# Village houses along both sides of the highway: some burning,
	# some with open doors and corpses, zombies already in the area.
	var models := ["house_old1", "house_old2", "house_old3", "house_country"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 4320
	var idx := 0
	for side in [-1.0, 1.0]:
		var x := -1310.0
		while x < -390.0:
			if absf(x + 700.0) > 70.0 and absf(x + 410.0) > 45.0 and not (side > 0.0 and x > -740.0 and x < -405.0):
				var z: float = side * rng.randf_range(19.0, 27.0)
				var yaw := PI if side < 0.0 else 0.0
				_place_house_model(group, physics, models[idx % models.size()], Vector3(x, 0, z), yaw + rng.randf_range(-0.08, 0.08), 1.1)
				# open door: dark doorway facing the road
				var door := MeshInstance3D.new()
				var db := BoxMesh.new()
				db.size = Vector3(1.0, 2.1, 0.08)
				door.mesh = db
				var dm := StandardMaterial3D.new()
				dm.albedo_color = Color(0.03, 0.03, 0.03)
				door.material_override = dm
				door.position = Vector3(x + rng.randf_range(-1.5, 1.5), 1.05, z - side * 3.6)
				group.add_child(door)
				if idx % 3 == 0 and effects != null:
					effects.add_ambient_fire(Vector3(x, 1.6, z), 1.15)
				if idx % 2 == 0:
					_build_corpse(group, Vector3(x + 2.2, 0, z - side * 5.2), rng.randf() * TAU, idx % 12)
				idx += 1
			x += rng.randf_range(78.0, 118.0)


static func _build_village_gas(group: Node3D, physics: Node, mat_dirt: Material) -> void:
	pass # soviet gas station removed by Sasha

static func _build_po2_fence(group: Node3D, physics: Node) -> void:
	# Supplied PO-2 concrete fence panels along the base east perimeter.
	var scene: PackedScene = load("res://models/props/fence_po2.glb")
	if scene == null:
		return
	for i in 34:
		var z := -68.0 + float(i) * 2.9
		if z > -6.0 and z < 8.0:
			continue # gate opening
		var inst: Node3D = scene.instantiate()
		inst.position = Vector3(-1374.5, 1.55, z)
		inst.scale = Vector3(2.2, 2.2, 2.05)
		inst.rotation.y = PI * 0.5
		group.add_child(inst)
		for mi in inst.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			(mi as MeshInstance3D).visibility_range_end = 260.0
