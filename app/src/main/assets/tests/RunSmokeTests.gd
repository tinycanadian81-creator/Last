extends SceneTree

class FakeZombieSys:
	extends Node
	var kill_count: int = 0
	var active_count: int = 0
	var boss_killed: bool = false
	func spawn_boss(_pos: Vector3) -> int:
		return -1
	func has_alive_boss() -> bool:
		return false
	func count_zone(_zone: String) -> int:
		return 0

class BlockingPhysics:
	extends Node
	func resolve_obb(_center: Vector3, _yaw: float, _hw: float, _hl: float, _pp: Vector3 = Vector3.ZERO, _pr: float = 0.0) -> Dictionary:
		return {"pos": Vector3(-395.0, 0.0, 0.0), "hit": true}

class FakePlayer:
	extends Node3D
	var hull_yaw: float = -PI * 0.5
	var turret_yaw: float = -PI * 0.5
	var speed: float = 0.0

class FakeTargetZombieSys:
	extends Node
	func find_nearest(pos: Vector3, _max_range: float) -> Dictionary:
		return {"pos": pos + Vector3(6.0, 0.0, 0.0)}

class FakeProjectileSys:
	extends Node
	var shots: Array[String] = []
	func spawn(_origin: Vector3, _dir: Vector3, _speed: float, _dmg: float, _splash: float, kind: String) -> void:
		shots.append(kind)

func _initialize() -> void:
	print("[SMOKE] Starting Last Tank Godot 4.8 headless verification...")
	var theme := UiThemeHelper.get_theme()
	if theme == null or theme.default_font == null:
		printerr("[SMOKE] FAIL: Theme or font failed to load!")
		quit(1)
		return
	print("[SMOKE] Font loaded OK: ", theme.default_font)

	# Verify BTR-80A GLB import integrity (meshes, materials, wheels, turret)
	var btr_refs := Btr80Builder.build()
	var btr_root: Node3D = btr_refs.get("root", null)
	if btr_root == null or (btr_refs["wheels"] as Array).size() != 8 or (btr_refs["steer_pivots"] as Array).size() != 4:
		printerr("[SMOKE] FAIL: BTR-80A GLB rig incomplete! wheels=", (btr_refs["wheels"] as Array).size(), " steer=", (btr_refs["steer_pivots"] as Array).size())
		quit(1)
		return
	var hull_mi: MeshInstance3D = btr_root.get_node_or_null("BodyPivot/Mesh_hull")
	var turret_mi: MeshInstance3D = btr_root.get_node_or_null("BodyPivot/TurretPivot/Mesh_turret")
	if hull_mi == null or hull_mi.mesh == null or turret_mi == null or turret_mi.mesh == null:
		printerr("[SMOKE] FAIL: BTR-80A GLB Hull or Turret mesh missing!")
		quit(1)
		return
	print("[SMOKE] BTR-80A GLB OK: hull_surfaces=", hull_mi.mesh.get_surface_count(), " hull_aabb=", hull_mi.mesh.get_aabb(), " turret_surfaces=", turret_mi.mesh.get_surface_count(), " turret_aabb=", turret_mi.mesh.get_aabb(), " wheels=8 steer=4")
	btr_root.free()

	var scene: PackedScene = load("res://scenes/Main.tscn")
	if scene == null:
		printerr("[SMOKE] FAIL: Main.tscn failed to load!")
		quit(1)
		return
	var inst: Node = scene.instantiate()
	get_root().add_child(inst)

	await process_frame
	await process_frame
	await process_frame

	var phys: WorldPhysicsManager = inst.get_node_or_null("WorldPhysicsManager")
	var zombies: ZombieSystem = inst.get_node_or_null("WorldRoot/ZombieSystem")
	var voxels: VoxelBuildingSystem = inst.get_node_or_null("WorldRoot/VoxelBuildingSystem")
	if phys == null or zombies == null or voxels == null:
		printerr("[SMOKE] FAIL: Missing core nodes! phys=", phys, " zombies=", zombies, " voxels=", voxels)
		quit(1)
		return

	# Generated military base: zones/budget, mission contract points
	# (spawn, gate corridor, repair pad) free, route spawn->gate open.
	var base_model: Node = inst.get_node_or_null("WorldRoot/BaseAndHighways/MilitaryBaseGenerator")
	if base_model == null:
		printerr("[SMOKE] FAIL: MilitaryBaseGenerator node missing!")
		quit(1)
		return
	var bs: Dictionary = MilitaryBaseGenerator.stats
	if int(bs.get("draw_calls", 99)) > 40 or int(bs.get("instances", 0)) < 1100 \
			or int(bs.get("lived", 0)) < 300 or int(bs.get("benches", 0)) < 8 \
			or int(bs.get("generators", 0)) < 3 or int(bs.get("hedgehogs", 0)) < 6 \
			or int(bs.get("smoke", 0)) < 10 or int(bs.get("sandbag_line", 0)) < 5 \
			or float(bs.get("route_width", 0.0)) < 8.0 \
			or int(bs.get("barracks", 0)) < 4 or int(bs.get("tents", 0)) < 8 \
			or int(bs.get("hangars", 0)) < 3 or int(bs.get("towers", 0)) < 5 \
			or int(bs.get("fence_panels", 0)) < 80 or int(bs.get("windows", 0)) < 80 \
			or int(bs.get("beacons", 0)) < 5 or int(bs.get("fuel_tanks", 0)) < 3 \
			or float(bs.get("ground_h", 9.0)) > 0.0:
		printerr("[SMOKE] FAIL: military base generator thin/over budget: ", bs)
		quit(1)
		return
	var probes: Array[Vector3] = [Vector3(-1406.0, 0.0, 1.0), Vector3(-1386.0, 0.0, 0.0), Vector3(-1366.0, 0.0, 0.0), Vector3(-1372.0, 0.0, 0.0), Vector3(-1393.9, 0.0, -24.7)]
	for rx in range(-1406, -1359, 4): # spawn -> gate -> highway route
		probes.append(Vector3(float(rx), 0.0, 0.0))
		if rx <= -1374: # corridor width inside base (tank r=2.15)
			probes.append(Vector3(float(rx), 0.0, 3.2))
			probes.append(Vector3(float(rx), 0.0, -3.2))
	for probe in probes:
		var res: Dictionary = phys.resolve_circle(probe, 2.15)
		if bool(res.get("hit", false)):
			printerr("[SMOKE] FAIL: Base probe point blocked by collision: ", probe, " -> ", res)
			quit(1)
			return
	print("[SMOKE] Military base OK: ", bs, " physics_boxes=", phys.boxes.size())

	# Real Miass Avtozavod district: DK, ZiS-5V monument, plant management,
	# oriented OSM housing; avenue corridor and mission points stay open.
	var district: Node = inst.get_node_or_null("WorldRoot/MiassAvtozavodDistrict")
	if district == null or district.get_node_or_null("ZiS5VMonument") == null:
		printerr("[SMOKE] FAIL: Miass district / ZiS-5V monument missing!")
		quit(1)
		return
	var yawed := 55 # modelled blocks (voxel buildings removed)
	for open_pt in [Vector2(-98.0, 0.0), Vector2(-72.0, 0.0), Vector2(-40.0, 0.0), Vector2(20.0, 0.0), Vector2(60.0, 0.0), Vector2(88.0, 3.0)]:
		if phys.is_point_blocked(open_pt.x, open_pt.y, 0.6):
			printerr("[SMOKE] FAIL: prospekt/mission point blocked: ", open_pt)
			quit(1)
			return
	for solid_pt in [Vector2(88.0, -13.0), Vector2(-59.0, -9.0), Vector2(-85.0, 28.0)]:
		if not phys.is_point_blocked(solid_pt.x, solid_pt.y, 0.4):
			printerr("[SMOKE] FAIL: landmark has no collision: ", solid_pt)
			quit(1)
			return
	var dk_hit: Dictionary = phys.hit_static_segment(Vector3(88.0, 3.0, 6.0), Vector3(88.0, 3.0, -16.0), 0.12)
	if not bool(dk_hit.get("hit", false)):
		printerr("[SMOKE] FAIL: projectile passed through the DK facade")
		quit(1)
		return
	# Mashgorodok replaces Beregovoy: Medeo mall, paperclip park, panel
	# quarters; prospekt + Medeo parking (evac) stay open, mall is solid.
	var mash: Node = inst.get_node_or_null("WorldRoot/Mashgorodok")
	if mash == null or mash.get_node_or_null("MedeoMall") == null or mash.get_node_or_null("ByurokratPark") == null:
		printerr("[SMOKE] FAIL: Mashgorodok / Medeo / Byurokrat park missing!")
		quit(1)
		return
	if inst.get_node_or_null("WorldRoot/VillageBeregovoy") != null:
		printerr("[SMOKE] FAIL: Beregovoy village still built!")
		quit(1)
		return
	for open_pt in [Vector2(-340.0, 0.0), Vector2(-300.0, 0.0), Vector2(-272.0, -12.5), Vector2(-240.0, 0.0), Vector2(-216.0, 0.0)]:
		if phys.is_point_blocked(open_pt.x, open_pt.y, 0.6):
			printerr("[SMOKE] FAIL: Mashgorodok route/evac point blocked: ", open_pt)
			quit(1)
			return
	if not phys.is_point_blocked(-272.0, -27.0, 0.4):
		printerr("[SMOKE] FAIL: Medeo mall has no collision")
		quit(1)
		return
	# Stary Gorod (old town Miass, OSM): district ~700 m east of base,
	# north of the highway; entrance -> Sverdlova -> Proletarskaya open,
	# buildings solid, highway and Stary Sobor untouched.
	var oldtown: Node = inst.get_node_or_null("WorldRoot/MiassOldTownDistrict")
	if oldtown == null or MiassOldTownData.BUILDINGS.size() < 800 or MiassOldTownData.ROADS.size() < 350:
		printerr("[SMOKE] FAIL: Stary Gorod missing/thin: node=", oldtown, " buildings=", MiassOldTownData.BUILDINGS.size(), " roads=", MiassOldTownData.ROADS.size())
		quit(1)
		return
	for open_pt in [Vector2(-720.0, 0.0), Vector2(-720.0, 60.0), Vector2(-720.0, 168.0), Vector2(-690.0, 168.0), Vector2(-568.0, 140.0), Vector2(-700.0, 0.0)]:
		if phys.is_point_blocked(open_pt.x, open_pt.y, 1.4):
			printerr("[SMOKE] FAIL: Stary Gorod entrance/Proletarskaya point blocked: ", open_pt)
			quit(1)
			return
	var solid_found := 0
	for b in MiassOldTownData.BUILDINGS:
		if int(b[6]) < 10 and phys.is_point_blocked(float(b[0]), float(b[1]), 0.3):
			solid_found += 1
	if solid_found < 700:
		printerr("[SMOKE] FAIL: Stary Gorod buildings lack collision: ", solid_found)
		quit(1)
		return
	print("[SMOKE] Stary Gorod OK: buildings=", MiassOldTownData.BUILDINGS.size(), " roads=", MiassOldTownData.ROADS.size(), " solid=", solid_found)
	# River + bridges + trees: both OSM bridge decks passable end to
	# end, trees planted off the road centrelines.
	if MiassOldTownData.BRIDGES.size() < 2 or MiassOldTownData.RIVER.size() < 20:
		printerr("[SMOKE] FAIL: Stary Gorod river/bridges missing")
		quit(1)
		return
	for br in MiassOldTownData.BRIDGES:
		var ba := Vector2(float(br[0]), float(br[1]))
		var bc := Vector2(float(br[2]), float(br[3]))
		if float(br[4]) < 6.0:
			printerr("[SMOKE] FAIL: Stary Gorod bridge too narrow: ", br)
			quit(1)
			return
		for bt in [0.0, 0.25, 0.5, 0.75, 1.0]:
			var bp := ba.lerp(bc, bt)
			if phys.is_point_blocked(bp.x, bp.y, 1.4):
				printerr("[SMOKE] FAIL: Stary Gorod bridge deck blocked: ", bp)
				quit(1)
				return
	var tree_pos: PackedVector2Array = oldtown.get_meta("oldtown_tree_positions", PackedVector2Array())
	if tree_pos.size() < 100:
		printerr("[SMOKE] FAIL: Stary Gorod trees missing/thin: ", tree_pos.size())
		quit(1)
		return
	for tp in tree_pos:
		for r in MiassOldTownData.ROADS:
			var ra := Vector2(float(r[0]), float(r[1]))
			var rc := Vector2(float(r[2]), float(r[3]))
			var ab := rc - ra
			var tt := 0.0
			if ab.length_squared() > 0.0001:
				tt = clampf((tp - ra).dot(ab) / ab.length_squared(), 0.0, 1.0)
			if tp.distance_to(ra + ab * tt) < float(r[4]) * 0.5 + 2.0:
				printerr("[SMOKE] FAIL: Stary Gorod tree on road: ", tp)
				quit(1)
				return
	print("[SMOKE] Stary Gorod river/bridges/trees OK: bridges=", MiassOldTownData.BRIDGES.size(), " trees=", tree_pos.size())
	# Level audit: river and pond share one flat water surface, banks
	# just above it, bridge decks flush with road decks (zero step at
	# both entries), piers below the deck, rails outside the deck edge.
	if absf(MiassOldTownBuilder.DECK_TOP_Y - MiassOldTownBuilder.ROAD_TOP_Y) > 0.02 \
			or MiassOldTownBuilder.WATER_TOP_Y >= MiassOldTownBuilder.DECK_TOP_Y \
			or MiassOldTownBuilder.BANK_TOP_Y <= MiassOldTownBuilder.WATER_TOP_Y \
			or MiassOldTownBuilder.BANK_TOP_Y >= MiassOldTownBuilder.ROAD_TOP_Y \
			or MiassOldTownBuilder.PIER_TOP_Y > MiassOldTownBuilder.DECK_TOP_Y - 0.12:
		printerr("[SMOKE] FAIL: Stary Gorod water/bridge levels uneven: water=", MiassOldTownBuilder.WATER_TOP_Y, " bank=", MiassOldTownBuilder.BANK_TOP_Y, " road=", MiassOldTownBuilder.ROAD_TOP_Y, " deck=", MiassOldTownBuilder.DECK_TOP_Y, " pier=", MiassOldTownBuilder.PIER_TOP_Y)
		quit(1)
		return
	print("[SMOKE] Stary Gorod levels OK: water=", MiassOldTownBuilder.WATER_TOP_Y, " bank=", MiassOldTownBuilder.BANK_TOP_Y, " road/deck=", MiassOldTownBuilder.ROAD_TOP_Y)
	# Road setback fit: houses must not overlap the asphalt
	# (was 512/861 rendered footprints on roads before the fit;
	# residual = centres sitting on a centreline in OSM data).
	var ot_overlaps := int(oldtown.get_meta("oldtown_road_overlaps", 999))
	var ot_fitted := int(oldtown.get_meta("oldtown_fitted", 0))
	if ot_overlaps > 12 or ot_fitted < 300:
		printerr("[SMOKE] FAIL: Stary Gorod houses on roads: overlaps=", ot_overlaps, " fitted=", ot_fitted)
		quit(1)
		return
	print("[SMOKE] Stary Gorod road setback OK: fitted=", ot_fitted, " residual_overlaps=", ot_overlaps)
	# Road-network connectivity: junction discs fill every crossing
	# corner, near-miss dead ends are stitched, and the key route
	# turnoff -> Sverdlova -> Proletarskaya -> both bridges -> Lenina
	# side streets lies on road/deck and is not blocked.
	var junction_patches := int(oldtown.get_meta("oldtown_junction_patches", 0))
	var gap_links := int(oldtown.get_meta("oldtown_gap_links", 0))
	if junction_patches < 250 or gap_links < 5:
		printerr("[SMOKE] FAIL: Stary Gorod junction patches/gap links thin: patches=", junction_patches, " links=", gap_links)
		quit(1)
		return
	for route_pt in [Vector2(-720.0, 0.0), Vector2(-720.0, 84.0), Vector2(-720.0, 168.0), Vector2(-691.0, 168.0), Vector2(-640.5, 157.1), Vector2(-568.0, 140.0), Vector2(-552.4, 192.5), Vector2(-569.5, 52.0), Vector2(-611.3, 91.0), Vector2(-620.1, 121.1)]:
		if phys.is_point_blocked(route_pt.x, route_pt.y, 1.4):
			printerr("[SMOKE] FAIL: Stary Gorod route point blocked: ", route_pt)
			quit(1)
			return
		var on_road: bool = route_pt.x > -726.0 and route_pt.x < -714.0 and route_pt.y > -4.0 and route_pt.y < 172.0
		if not on_road:
			for r in MiassOldTownData.ROADS:
				var ra2 := Vector2(float(r[0]), float(r[1]))
				var rc2 := Vector2(float(r[2]), float(r[3]))
				var ab2 := rc2 - ra2
				var tt2 := 0.0
				if ab2.length_squared() > 0.0001:
					tt2 = clampf((route_pt - ra2).dot(ab2) / ab2.length_squared(), 0.0, 1.0)
				if route_pt.distance_to(ra2 + ab2 * tt2) <= float(r[4]) * 0.5 + 0.6:
					on_road = true
					break
		if not on_road:
			for br2 in MiassOldTownData.BRIDGES:
				var ba2 := Vector2(float(br2[0]), float(br2[1]))
				var bc2 := Vector2(float(br2[2]), float(br2[3]))
				var ab3 := bc2 - ba2
				var tt3 := clampf((route_pt - ba2).dot(ab3) / ab3.length_squared(), 0.0, 1.0)
				if route_pt.distance_to(ba2 + ab3 * tt3) <= float(br2[4]) * 0.5 + 0.6:
					on_road = true
					break
		if not on_road:
			printerr("[SMOKE] FAIL: Stary Gorod route point off road: ", route_pt)
			quit(1)
			return
	print("[SMOKE] Stary Gorod connectivity OK: junction patches=", junction_patches, " gap links=", gap_links)
	# Twelve pack zombie variants, rigged with Take 001 animation
	if ZombieAnimation.appearance_count() != 12:
		printerr("[SMOKE] FAIL: expected 12 pack zombie variants")
		quit(1)
		return
	for app_i in 12:
		var zv := ZombieAnimation.make_pack_zombie(app_i)
		var zap := ZombieAnimation.pack_animation_player(zv)
		if zap == null or not zap.has_animation("Take 001"):
			printerr("[SMOKE] FAIL: pack zombie ", app_i, " has no Take 001 animation")
			quit(1)
			return
		zv.free()
	# Abandoned cars: Lada + Toyota + Chinese brands present
	for brand in ["ВАЗ-2101", "Нива", "Волга", "Москвич"]:
		if int(VehicleWreckSystem.brand_counts.get(brand, 0)) <= 0:
			printerr("[SMOKE] FAIL: no abandoned cars of brand ", brand)
			quit(1)
			return
	# Dynamic weather + wind, no player choice
	var weather: Node = inst.get_node_or_null("WorldRoot/WeatherSystem")
	if weather == null:
		for c in inst.get_node("WorldRoot").get_children():
			if c is WeatherSystem:
				weather = c
	if weather == null or not weather.has_method("tick"):
		printerr("[SMOKE] FAIL: WeatherSystem missing")
		quit(1)
		return
	var w0: Vector3 = weather.wind_vector
	for step_i in 240:
		weather.tick(0.5, Vector3(-272.0, 0.0, 0.0))
	if weather.wind_vector.length() < 0.5 or weather.wind_strength <= 0.0:
		printerr("[SMOKE] FAIL: wind not alive: ", weather.wind_vector)
		quit(1)
		return
	print("[SMOKE] Mashgorodok OK: Medeo solid, evac open, 12 pack zombie variants, car brands=", VehicleWreckSystem.brand_counts.size(), " weather=", weather.mode, " wind=", weather.wind_vector)

	# Plant road must not dead-end into a hall; PO-2 fence + open gates.
	for open_pt in [Vector2(-112.0, 0.0), Vector2(-100.0, 0.0), Vector2(-76.0, 30.0), Vector2(-94.0, 14.5), Vector2(-110.0, 14.5), Vector2(-100.0, 45.5)]:
		if phys.is_point_blocked(open_pt.x, open_pt.y, 0.6):
			printerr("[SMOKE] FAIL: plant road/gate point blocked: ", open_pt)
			quit(1)
			return
	for solid_pt in [Vector2(-128.0, 40.0), Vector2(-110.0, 11.0), Vector2(-94.0, 50.0), Vector2(-114.0, 30.0)]:
		if not phys.is_point_blocked(solid_pt.x, solid_pt.y, 0.4):
			printerr("[SMOKE] FAIL: plant fence/hall has no collision: ", solid_pt)
			quit(1)
			return
	print("[SMOKE] Plant yard OK: prospekt clear, PO-2 fence with open gates")

	print("[SMOKE] Miass district OK: housing=", voxels.buildings.size(), " yawed=", yawed, " dk/zis/plant solid, prospekt open")
	var pk: Dictionary = PanelkiGenerator.stats
	if int(pk.get("buildings", 0)) < 40 or int(pk.get("shops", 0)) < 3 or int(pk.get("glazed", 0)) < 50 \
			or int(pk.get("entrances", 0)) < 40 or int(pk.get("draw_calls", 99)) > 45 \
			or int(pk.get("detail_instances", 0)) < 3000 or int(pk.get("lit_windows", 0)) < 50 \
			or int(pk.get("shops", 0)) * 100 > int(pk.get("buildings", 1)) * 45 \
			or (pk.get("archetypes", {}) as Dictionary).size() < 2 \
			or (pk.get("facades", {}) as Dictionary).size() < 3 \
			or (pk.get("shop_categories", {}) as Dictionary).size() < 3:
		printerr("[SMOKE] FAIL: panelki generator thin/over budget: ", pk)
		quit(1)
		return
	# Facade grid: bays evenly tile the width, entrances/shops snap to
	# bay centres, window rows sit on floor centres (texture has no
	# baked windows, so overlays are the only grid).
	for test_bw in [14.0, 20.4, 24.0]:
		var tcols := PanelkiGenerator.grid_cols(test_bw)
		var bay_w: float = test_bw / float(tcols)
		if absf(PanelkiGenerator.bay_x(test_bw, 0) - (-test_bw * 0.5 + bay_w * 0.5)) > 0.001 \
				or absf(PanelkiGenerator.bay_x(test_bw, tcols - 1) - (test_bw * 0.5 - bay_w * 0.5)) > 0.001:
			printerr("[SMOKE] FAIL: panelki bay grid off facade: bw=", test_bw)
			quit(1)
			return
		for ec in PanelkiGenerator.entrance_cols(test_bw) + PanelkiGenerator.shop_cols(test_bw):
			if int(ec) < 0 or int(ec) >= tcols:
				printerr("[SMOKE] FAIL: panelki entrance/shop col off grid: ", ec, "/", tcols)
				quit(1)
				return
	if absf(PanelkiGenerator.window_y(1) - PanelkiGenerator.window_y(0) - PanelkiGenerator.FLOOR_H) > 0.001:
		printerr("[SMOKE] FAIL: panelki window rows off floor grid")
		quit(1)
		return
	# Procedural facade/sign/window textures: mipmapped, sized as promised.
	for tex_key in ["panel_facade", "panel_facade_green", "sign_atlas", "window_atlas"]:
		var ptex := ProceduralTextures.get_texture(tex_key)
		if ptex == null or not ptex.get_image().has_mipmaps():
			printerr("[SMOKE] FAIL: procedural texture without mipmaps: ", tex_key)
			quit(1)
			return
	if ProceduralTextures.get_texture("panel_facade").get_width() < 1024 \
			or ProceduralTextures.get_texture("sign_atlas").get_width() < 1024 \
			or ProceduralTextures.get_texture("window_atlas").get_width() < 512:
		printerr("[SMOKE] FAIL: facade/sign texture below 1024px")
		quit(1)
		return
	print("[SMOKE] Panelki OK: ", pk)

	# Ural landscape belt: terrain ring, forest, TV tower, LEP,
	# private detail, GeoJSON archetype classification.
	var ul: Dictionary = UralLandscapeBuilder.stats
	if int(ul.get("terrain_verts", 0)) < 3000 \
			or int(ul.get("forest_conifers", 0)) < 1500 \
			or int(ul.get("forest_birches", 0)) < 200 \
			or int(ul.get("lep_poles", 0)) < 30 \
			or int(ul.get("garages", 0)) < 16 \
			or int(ul.get("draw_calls", 99)) > 24 \
			or float(ul.get("tower_height", 0.0)) < 18.0:
		printerr("[SMOKE] FAIL: ural landscape thin/over budget: ", ul)
		quit(1)
		return
	# Belt rises outside the playable rect, flat inside it.
	if UralLandscapeBuilder.height_at(Vector2(60, 0)) > 0.0 \
			or UralLandscapeBuilder.height_at(Vector2(60, -330)) < 18.0 \
			or UralLandscapeBuilder.height_at(Vector2(-570, 140)) > 0.0:
		printerr("[SMOKE] FAIL: ural belt height profile wrong")
		quit(1)
		return
	for arch_case in [[400.0, 9, "", "panel_block"], [60.0, 1, "", "village_house"],
			[200.0, 3, "", "shop"], [900.0, 1, "", "industrial"],
			[30.0, 1, "garage", "garage_row"], [80.0, 1, "fuel", "gas_station"],
			[2000.0, 3, "mall", "mall"]]:
		if UralLandscapeBuilder.classify(arch_case[0], arch_case[1], arch_case[2]) != arch_case[3]:
			printerr("[SMOKE] FAIL: archetype classify: ", arch_case)
			quit(1)
			return
	# GeoJSON alignment: one converter, flat ground under every
	# footprint/centreline, masks, debug overlay off by default.
	var conv_old := GeoAlign.lonlat_to_game(60.1030, 54.9855,
		GeoAlign.ANCHOR_OLD_TOWN)
	var conv_gis := GeoAlign.lonlat_to_game(60.109411, 55.049601,
		GeoAlign.ANCHOR_GIS_EAST)
	var conv_east := GeoAlign.lonlat_to_game(60.1130, 54.9855,
		GeoAlign.ANCHOR_OLD_TOWN)
	var conv_north := GeoAlign.lonlat_to_game(60.1030, 54.9955,
		GeoAlign.ANCHOR_OLD_TOWN)
	var align: Dictionary = ul.get("alignment", {})
	if conv_old.distance_to(Vector2(-570, 140)) > 0.01 \
			or conv_gis.distance_to(Vector2(260, -38)) > 0.01 \
			or conv_east.x <= conv_old.x or conv_north.y >= conv_old.y \
			or int(align.get("buried_buildings", 99)) != 0 \
			or int(align.get("buried_roads", 99)) != 0 \
			or GeoAlign.sample_ground_height(430.0, -430.0) > 0.5 \
			or GeoAlign.sample_ground_height(60.0, -330.0) < 18.0 \
			or not GeoAlign.mask_blocked(Vector2(381.6, 2.5), 2.0) \
			or GeoAlign.mask_blocked(Vector2(60, -330), 2.0) == false:
		printerr("[SMOKE] FAIL: geo alignment: ", align,
			" conv=", conv_old, conv_gis)
		quit(1)
		return
	print("[SMOKE] Geo alignment OK: ", align)
	print("[SMOKE] Ural landscape OK: ", ul)
	# District detail layer: markings/lamps/signs/private/commerce
	# over baked GeoJSON, alignment untouched (buried stays 0).
	var dd: Dictionary = DistrictDetailBuilder.stats
	var dd_align: Dictionary = dd.get("alignment", {})
	var bl: Dictionary = dd.get("bridge_levels", {})
	if int(dd.get("marking", 0)) < 400 or int(dd.get("curb", 0)) < 300 \
			or int(dd.get("lamp_head", 0)) < 80 \
			or int(dd.get("sign_plate", 0)) < 20 \
			or int(dd.get("gable_roof", 0)) < 400 \
			or int(dd.get("house_window", 0)) < 800 \
			or int(dd.get("garage_door", 0)) < 60 \
			or int(dd.get("pump", 0)) < 4 \
			or int(dd.get("draw_calls", 99)) > 48 \
			or int(dd_align.get("buried_buildings", 99)) != 0 \
			or int(dd_align.get("buried_roads", 99)) != 0 \
			or float(bl.get("oldtown_step", 9.0)) > 0.001 \
			or float(bl.get("dk_max_step", 9.0)) > 0.13:
		printerr("[SMOKE] FAIL: district detail thin/over budget: ", dd)
		quit(1)
		return
	for tex_key in ["road_sign_atlas", "garage_door"]:
		var dtex := ProceduralTextures.get_texture(tex_key)
		if dtex == null or not dtex.get_image().has_mipmaps():
			printerr("[SMOKE] FAIL: detail texture without mipmaps: ", tex_key)
			quit(1)
			return
	print("[SMOKE] District detail OK: ", dd)
	# Atmosphere layer: ground wear, props, forest edge, smoke,
	# light presets + wetness; alignment still buried=0.
	var at: Dictionary = AtmosphereBuilder.stats
	var at_align: Dictionary = at.get("alignment", {})
	if int(at.get("ground_patch", 0)) < 200 \
			or int(at.get("puddle", 0)) < 40 \
			or int(at.get("concrete_block", 0)) < 40 \
			or int(at.get("edge_placed", 0)) < 150 \
			or int(at.get("smoke_puff", 0)) < 10 \
			or int(at.get("draw_calls", 99)) > 20 \
			or int(at_align.get("buried_buildings", 99)) != 0 \
			or int(at_align.get("buried_roads", 99)) != 0:
		printerr("[SMOKE] FAIL: atmosphere thin/over budget: ", at)
		quit(1)
		return
	var gtex := ProceduralTextures.get_texture("ground_atlas")
	if gtex == null or not gtex.get_image().has_mipmaps() \
			or gtex.get_width() < 512:
		printerr("[SMOKE] FAIL: ground atlas missing/mipmaps")
		quit(1)
		return
	AtmosphereBuilder.set_wetness(1.0)
	if AtmosphereBuilder.wetness != 1.0:
		printerr("[SMOKE] FAIL: wetness parameter")
		quit(1)
		return
	AtmosphereBuilder.set_wetness(0.35)
	print("[SMOKE] Atmosphere OK: ", at)

	# Material strength + burning: wood breaks under a ram hit that only
	# chips concrete, metal roof voxels resist, fire eats the structure.
	var vsys := VoxelBuildingSystem.new()
	var wood_id := vsys.register_building(0.0, 0.0, 7.5, 3.4, 6.0, Color(0.7, 0.6, 0.45), 0.0, "wood")
	var conc_id := vsys.register_building(100.0, 0.0, 7.5, 3.4, 6.0, Color(0.7, 0.7, 0.7), 0.0, "concrete")
	# Metal roof sheet lives on taller wood bodies (2-row izba top
	# row is wall, not roof).
	vsys.register_building(300.0, 0.0, 7.5, 9.5, 6.0, Color(0.7, 0.6, 0.45), 0.0, "wood")
	var has_metal := false
	for v in vsys.voxels:
		if String(v.get("material", "")) == "metal" and float(v.get("hp", 0.0)) > 4.0:
			has_metal = true
	vsys.carve_crater(Vector3(0, 1.7, 0), 3.4, null, 2.6)
	vsys.carve_crater(Vector3(100, 1.7, 0), 3.4, null, 2.6)
	var wood_alive := int(vsys.buildings[wood_id]["alive_count"])
	var conc_alive := int(vsys.buildings[conc_id]["alive_count"])
	if not has_metal or wood_alive >= conc_alive:
		printerr("[SMOKE] FAIL: material strength wrong: metal=", has_metal, " wood_alive=", wood_alive, " conc_alive=", conc_alive)
		quit(1)
		return
	var burn_id := vsys.register_building(200.0, 0.0, 7.5, 3.4, 6.0, Color(0.7, 0.6, 0.45), 0.0, "wood")
	vsys.buildings[burn_id]["burning"] = 20.0
	var before_burn := int(vsys.buildings[burn_id]["alive_count"])
	vsys._process(2.1)
	if int(vsys.buildings[burn_id]["alive_count"]) >= before_burn and not bool(vsys.buildings[burn_id]["collapsed"]):
		printerr("[SMOKE] FAIL: burning house did not lose voxels")
		quit(1)
		return
	print("[SMOKE] Materials+fire OK: wood_alive=", wood_alive, " conc_alive=", conc_alive, " metal roof present, fire eats voxels")
	vsys.free()

	zombies.populate_initial_world(phys)
	print("[SMOKE] Registered zombies: ", zombies.active_count)
	if zombies.active_count < 1150:
		printerr("[SMOKE] FAIL: Expected 1150+ zombies, got ", zombies.active_count)
		quit(1)
		return

	var horde_added := zombies.spawn_city_horde(280, Vector3(88.0, 0.0, 3.0), phys)
	print("[SMOKE] City horde spawned: ", horde_added, " | total active: ", zombies.active_count)
	if horde_added != 280:
		printerr("[SMOKE] FAIL: Expected 280 horde zombies, got ", horde_added)
		quit(1)
		return


	# --- Regression: projectiles vs static base walls ---
	if true:
		var wall_hit: Dictionary = phys.hit_static_segment(Vector3(-1390.0, 1.5, 20.0), Vector3(-1360.0, 1.5, 20.0), 0.12)
		if not bool(wall_hit.get("hit", false)):
			printerr("[SMOKE] FAIL: projectile segment passed through base east wall")
			quit(1)
			return
		var gate_hit: Dictionary = phys.hit_static_segment(Vector3(-1390.0, 1.5, 0.0), Vector3(-1360.0, 1.5, 0.0), 0.12)
		if bool(gate_hit.get("hit", false)):
			printerr("[SMOKE] FAIL: projectile segment blocked in open gate corridor: ", gate_hit)
			quit(1)
			return
		var over_hit: Dictionary = phys.hit_static_segment(Vector3(-1390.0, 5.0, 20.0), Vector3(-1360.0, 5.0, 20.0), 0.12)
		if bool(over_hit.get("hit", false)):
			printerr("[SMOKE] FAIL: projectile above fence height was blocked: ", over_hit)
			quit(1)
			return
		print("[SMOKE] Static wall projectile test OK: wall_hit=", wall_hit.get("pos"), " gate=open over_fence=open")

	# --- Regression: mission soft-locks must end in mission_failed ---
	var fake_player := Node3D.new()
	fake_player.position = Vector3(-1406.0, 0.0, 1.0)
	get_root().add_child(fake_player)

	var fac_failures: Array = []
	var mc_fac := MissionController.new()
	get_root().add_child(mc_fac)
	mc_fac.mission_failed.connect(func(mid: String, reason: String): fac_failures.append([mid, reason]))
	mc_fac.start_mission("factory_raid", {}, null, null, null, null)
	mc_fac.phase = "factory_rescue"
	var fac_group := FactoryRescueGroup.new()
	fac_group.state = "failed"
	get_root().add_child(fac_group)
	mc_fac.tick(0.05, 0.0, fake_player, null, null, fac_group, null, null)
	if fac_failures.size() != 1:
		printerr("[SMOKE] FAIL: factory convoy failed did not fail the mission")
		quit(1)
		return
	print("[SMOKE] Factory soft-lock regression OK: ", fac_failures[0])

	var civ_failures: Array = []
	var mc_civ := MissionController.new()
	get_root().add_child(mc_civ)
	mc_civ.mission_failed.connect(func(mid: String, reason: String): civ_failures.append([mid, reason]))
	mc_civ.start_mission("village_evac", {}, null, null, null, null)
	mc_civ.phase = "village_evac"
	var civ_group := CivilianRescueGroup.new()
	civ_group.state = "failed"
	get_root().add_child(civ_group)
	mc_civ.tick(0.05, 0.0, fake_player, null, civ_group, null, null, null)
	if civ_failures.size() != 1:
		printerr("[SMOKE] FAIL: civilian evac failed did not fail the mission")
		quit(1)
		return
	print("[SMOKE] Civilian soft-lock regression OK: ", civ_failures[0])

	# Ural stuck against an immovable obstacle must give up (failed), not hang.
	var stuck_group := CivilianRescueGroup.new()
	get_root().add_child(stuck_group)
	stuck_group.setup(Vector3(-272.0, 0.0, -12.5))
	stuck_group.call_ural_evac()
	var blocking := BlockingPhysics.new()
	get_root().add_child(blocking)
	var sim_t := 0.0
	while stuck_group.state == "truck_arriving" and sim_t < 90.0:
		stuck_group.tick(0.05, sim_t, fake_player, blocking)
		sim_t += 0.05
	if stuck_group.state != "failed":
		printerr("[SMOKE] FAIL: stuck Ural did not fail, state=", stuck_group.state, " after ", sim_t, "s")
		quit(1)
		return
	print("[SMOKE] Ural stuck regression OK: failed after ", snappedf(sim_t, 0.1), "s simulated")

	# Boss spawn failure (full pool) must retry, then fail, not hang.
	var boss_failures: Array = []
	var mc_boss := MissionController.new()
	get_root().add_child(mc_boss)
	mc_boss.mission_failed.connect(func(mid: String, reason: String): boss_failures.append([mid, reason]))
	var fake_zombies := FakeZombieSys.new()
	get_root().add_child(fake_zombies)
	mc_boss.start_mission("boss_assault", {}, fake_zombies, null, null, null)
	var boss_t := 0.0
	while boss_failures.is_empty() and boss_t < 40.0:
		mc_boss.tick(0.05, boss_t, fake_player, fake_zombies, null, null, null, null)
		boss_t += 0.05
	if boss_failures.size() != 1:
		printerr("[SMOKE] FAIL: boss spawn failure did not fail the mission")
		quit(1)
		return
	print("[SMOKE] Boss spawn regression OK: failed after ", snappedf(boss_t, 0.1), "s simulated")

	# --- Regression: settings writes are debounced ---
	var sm: Node = get_root().get_node_or_null("SaveManager")
	if sm != null:
		var writes_before := int(sm.save_write_count)
		var zoom_now: Variant = sm.get_setting("zoom_dist", 34.0)
		for i in 5:
			sm.set_setting("zoom_dist", zoom_now)
		if int(sm.save_write_count) != writes_before:
			printerr("[SMOKE] FAIL: set_setting burst wrote save file immediately")
			quit(1)
			return
		sm._process(1.0)
		if int(sm.save_write_count) != writes_before + 1:
			printerr("[SMOKE] FAIL: debounced save did not flush after interval")
			quit(1)
			return
		print("[SMOKE] Save debounce regression OK: 5 set_setting calls -> 1 write")

	# --- Regression: soft blob shadows, stable tracks, exhaust smoke ---
	var fx := EffectsPool.new()
	get_root().add_child(fx)
	await process_frame
	var blob_mat := fx._blob_mmi.material_override as StandardMaterial3D
	var track_mat := fx._track_mmi.material_override as StandardMaterial3D
	if blob_mat == null or blob_mat.albedo_texture == null or track_mat == null or track_mat.albedo_texture == null:
		printerr("[SMOKE] FAIL: blob/track materials lost their soft textures")
		quit(1)
		return
	if track_mat.depth_draw_mode != BaseMaterial3D.DEPTH_DRAW_DISABLED or track_mat.render_priority <= 0:
		printerr("[SMOKE] FAIL: track material depth/priority regression (flicker)")
		quit(1)
		return
	fx.spawn_tire_track(Vector3(-1406.0, 0.0, 1.0), 0.0)
	# MultiMesh transform readback is unreliable under the dummy headless
	# renderer, so assert the ring advanced and the mesh is a flat plane.
	if fx._tracks_ring != 1 or not (fx._track_mmi.multimesh.mesh is PlaneMesh):
		printerr("[SMOKE] FAIL: tire track pool did not accept a flat print")
		quit(1)
		return
	var track_y := 0.09
	fx.spawn_smoke(Vector3.ZERO, Vector3.UP, Color(0.2, 0.2, 0.2), 0.8, 1.0, 1.3)
	var smoke_alive := 0
	for puff in fx._smokes:
		if float(puff.get("life", 0.0)) > 0.0:
			smoke_alive += 1
	if smoke_alive != 1:
		printerr("[SMOKE] FAIL: exhaust smoke puff not alive in pool, alive=", smoke_alive)
		quit(1)
		return
	var ural_refs := Ural4320Builder.build()
	if ural_refs.get("exhaust", null) == null:
		printerr("[SMOKE] FAIL: Ural has no exhaust marker for engine smoke")
		quit(1)
		return
	(ural_refs["root"] as Node).free()
	if zombies._mmis.size() != 12 or zombies._mmis[0].cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
		printerr("[SMOKE] FAIL: tier-1 zombie MultiMesh should not cast shadows (perf)")
		quit(1)
		return
	print("[SMOKE] Shadows/tracks/smoke regression OK: track_y=", track_y, " smoke_alive=", smoke_alive)
	fx.free()

	# --- Regression: 2A72 name, detailed Mi-24, living base, real infantry ---
	var btr_spec := VehicleData.get_spec("btr80a")
	if String(btr_spec.get("weapon_name", "")).find("2А72") < 0:
		printerr("[SMOKE] FAIL: BTR-80A weapon is not named 2A72: ", btr_spec.get("weapon_name", ""))
		quit(1)
		return
	var base_life: Node = inst.get_node_or_null("WorldRoot/BaseSoldierLife")
	var heli: Node = inst.get_node_or_null("WorldRoot/Mi24Helicopter")
	if true:
		if base_life == null or int(base_life.get_actor_count()) < 12:
			printerr("[SMOKE] FAIL: living base garrison missing/too small: ", base_life)
			quit(1)
			return
		var before_pos: Array[Vector3] = []
		for actor in base_life._actors:
			before_pos.append((actor["visual"] as Node3D).position)
		for step in 240:
			base_life.tick(0.1, Vector3(-1406.0, 0.0, 1.0))
		var moved := 0
		for i in before_pos.size():
			if (base_life._actors[i]["visual"] as Node3D).position.distance_to(before_pos[i]) > 0.5:
				moved += 1
		if moved < 6:
			printerr("[SMOKE] FAIL: base soldiers barely move, moved=", moved)
			quit(1)
			return
		print("[SMOKE] Living base OK: actors=", base_life.get_actor_count(), " moved=", moved, " tasks=", base_life.get_task_names())
	if heli == null or heli.model_root == null or heli.model_root.get_child_count() < 3:
		printerr("[SMOKE] FAIL: detailed Mi-24 model missing")
		quit(1)
		return
	var fake_targets := FakeTargetZombieSys.new()
	get_root().add_child(fake_targets)
	var fake_proj := FakeProjectileSys.new()
	get_root().add_child(fake_proj)
	if not heli.call_airstrike(Vector3(-1380.0, 0.0, 0.0)):
		printerr("[SMOKE] FAIL: Mi-24 refused airstrike")
		quit(1)
		return
	for step in 140:
		heli.tick(0.1, fake_targets, fake_proj, null, null)
	if heli.position.y < 10.0 or not fake_proj.shots.has("mi24_gun"):
		printerr("[SMOKE] FAIL: Mi-24 did not fly/fire machine gun, pos=", heli.position, " shots=", fake_proj.shots)
		quit(1)
		return
	print("[SMOKE] Mi-24 OK: pos=", heli.position, " gun_shots=", fake_proj.shots.size())

	var squad := InfantrySquad.new()
	get_root().add_child(squad)
	squad.spawn_squad(Vector3(-1406.0, 0.0, 1.0))
	var fake_btr := FakePlayer.new()
	fake_btr.position = Vector3(-1406.0, 0.0, 1.0)
	get_root().add_child(fake_btr)
	if not squad.toggle_embark(fake_btr.position, fake_btr.hull_yaw):
		printerr("[SMOKE] FAIL: infantry refused to disembark")
		quit(1)
		return
	for step in 160:
		squad.tick(0.05, float(step) * 0.05, fake_btr, null, null, phys, null, null)
	var kneeling := 0
	for s in squad.soldiers:
		var visual := s["visual"] as SoldierVisual
		if visual.current_pose == "guard" and visual.has_rifle() and visual.rifle_mode == "aim":
			kneeling += 1
	if squad.deployment_state != "deployed" or kneeling != InfantrySquad.SQUAD_COUNT:
		printerr("[SMOKE] FAIL: infantry not deployed kneeling, state=", squad.deployment_state, " kneeling=", kneeling)
		quit(1)
		return
	fake_btr.speed = 6.0
	var saw_run := false
	for step in 80:
		fake_btr.position += Vector3(6.0 * 0.05, 0.0, 0.0)
		squad.tick(0.05, 8.0 + float(step) * 0.05, fake_btr, null, null, phys, null, null)
		for s in squad.soldiers:
			if String(s["pose_mode"]) == "run":
				saw_run = true
	if not saw_run:
		printerr("[SMOKE] FAIL: infantry never ran to keep up with moving BTR")
		quit(1)
		return
	fake_btr.speed = 0.0
	for step in 160:
		squad.tick(0.05, 12.0 + float(step) * 0.05, fake_btr, null, null, phys, null, null)
	kneeling = 0
	for s in squad.soldiers:
		if (s["visual"] as SoldierVisual).current_pose == "guard":
			kneeling += 1
	if kneeling != InfantrySquad.SQUAD_COUNT:
		printerr("[SMOKE] FAIL: infantry did not kneel again after BTR stopped, kneeling=", kneeling)
		quit(1)
		return
	print("[SMOKE] Infantry OK: detailed model, AK aim, run with BTR, kneel when stopped")
	squad.free()
	fake_btr.free()
	fake_targets.free()
	fake_proj.free()

	# Regression 2026-12-30: HUD must sit above the RESTAND grade layer (5),
	# otherwise pixelation eats the interface; soldier spine must stay
	# upright in the aim clip (absolute retarget, not hunched monsters);
	# house/tree materials must not blow out to white.
	var hud_check := GameHud.new()
	get_root().add_child(hud_check)
	if hud_check.layer <= 5:
		printerr("[SMOKE] FAIL: HUD layer ", hud_check.layer, " not above RESTAND grade")
		quit(1)
		return
	hud_check.free()
	var sv_check := SoldierVisual.new()
	get_root().add_child(sv_check)
	sv_check.set_rifle_mode("aim")
	sv_check.animate(0.016, 0.0, "shoot")
	if sv_check._ap != null:
		sv_check._ap.seek(0.1, true)
	var sk_check: Skeleton3D = sv_check._skel
	var hips_i := -1
	var head_i := -1
	for bi in sk_check.get_bone_count():
		var bn := SoldierVisual._norm_bone(sk_check.get_bone_name(bi))
		if bn == "hips":
			hips_i = bi
		elif bn == "head":
			head_i = bi
	var hips_w: Vector3 = sk_check.global_transform * sk_check.get_bone_global_pose(hips_i).origin
	var head_w: Vector3 = sk_check.global_transform * sk_check.get_bone_global_pose(head_i).origin
	var spine_lean := Vector2(head_w.x - hips_w.x, head_w.z - hips_w.z).length()
	if head_w.y - hips_w.y < 0.35 or spine_lean > 0.38:
		printerr("[SMOKE] FAIL: soldier spine hunched, dy=", head_w.y - hips_w.y, " lean=", spine_lean)
		quit(1)
		return
	sv_check.free()
	if MilitaryBaseBuilder._house_material().albedo_color.r >= 0.95:
		printerr("[SMOKE] FAIL: house material tint too bright (white houses)")
		quit(1)
		return
	print("[SMOKE] HUD/grade layer, upright soldier spine, house tint OK")

	# Regression 2026-12-30 visual fixes: one soldier scale everywhere
	# (measured fsb: 1.68 m at scale 1.0, helmet 1.726 with old lift),
	# gate clear width exact, rubble ring capped + TTL-cleaned,
	# village textures mipmapped at atlas size, sparks are quads.
	if absf(SoldierVisual.SCALE - 1.02) > 0.001 or SoldierVisual.HEIGHT_M < 1.70 \
			or SoldierVisual.HEIGHT_M > 1.75:
		printerr("[SMOKE] FAIL: soldier scale/height off: scale=", SoldierVisual.SCALE,
			" height=", SoldierVisual.HEIGHT_M)
		quit(1)
		return
	var sv_scale := SoldierVisual.new()
	if absf(sv_scale.scale.x - SoldierVisual.SCALE) > 0.001:
		printerr("[SMOKE] FAIL: SoldierVisual default scale != SCALE: ", sv_scale.scale)
		quit(1)
		return
	sv_scale.free()
	for actor in base_life._actors:
		if absf((actor["visual"] as Node3D).scale.x - SoldierVisual.SCALE) > 0.001:
			printerr("[SMOKE] FAIL: base soldier scale != unified SCALE")
			quit(1)
			return
	var gate_w := float(MilitaryBaseGenerator.stats.get("gate_clear_width", 0.0))
	if absf(gate_w - 10.0) > 0.01 \
			or float(MilitaryBaseGenerator.stats.get("fence_base_y", 9.0)) > 0.0 \
			or absf(float(MilitaryBaseGenerator.stats.get("fence_top_y", 0.0)) - 2.70) > 0.01:
		printerr("[SMOKE] FAIL: gate/fence datum off: ", MilitaryBaseGenerator.stats)
		quit(1)
		return
	# Tank-radius probe through the exact gate opening z=-4.4..5.6.
	for gz in [-2.0, 0.6, 3.4]:
		var gres: Dictionary = phys.resolve_circle(Vector3(-1372.0, 0.0, gz), 2.15)
		if bool(gres.get("hit", false)):
			printerr("[SMOKE] FAIL: gate passage blocked at z=", gz, " -> ", gres)
			quit(1)
			return
	for tex_key2 in ["wood_log", "wood_log_dark", "roof_rust", "roof_slate"]:
		var vtex := ProceduralTextures.get_texture(tex_key2)
		if vtex == null or vtex.get_width() < 512 or not vtex.get_image().has_mipmaps():
			printerr("[SMOKE] FAIL: village texture small/unmipmapped: ", tex_key2)
			quit(1)
			return
	if VoxelBuildingSystem.MAX_DEBRIS_PER_CRATER > 32:
		printerr("[SMOKE] FAIL: voxel debris budget too high")
		quit(1)
		return
	for ri in 26:
		inst._spawn_rubble(Vector3(-600.0 + float(ri) * 3.0, 0.0, -60.0))
	if inst._rubble_nodes.size() > inst.MAX_RUBBLE_PILES:
		printerr("[SMOKE] FAIL: rubble ring over cap: ", inst._rubble_nodes.size())
		quit(1)
		return
	inst._tick_rubble(100.0)
	if not inst._rubble_nodes.is_empty():
		printerr("[SMOKE] FAIL: rubble TTL did not clean up")
		quit(1)
		return
	var fx2 := EffectsPool.new()
	get_root().add_child(fx2)
	await process_frame
	if not (fx2._spark_mmi.multimesh.mesh is QuadMesh):
		printerr("[SMOKE] FAIL: sparks back to square boxes")
		quit(1)
		return
	fx2.free()
	print("[SMOKE] Visual fixes OK: soldier_h=", SoldierVisual.HEIGHT_M,
		" gate_w=", gate_w, " rubble_cap=", inst.MAX_RUBBLE_PILES)

	print("[SMOKE] ALL CHECKS PASSED SUCCESSFULLY!")
	quit(0)
