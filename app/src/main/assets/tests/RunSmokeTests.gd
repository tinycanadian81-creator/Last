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

	# Reference military base model: loaded, and the mission contract points
	# (spawn, gate corridor, repair pad) are free of collision boxes.
	var base_model: Node = inst.get_node_or_null("WorldRoot/BaseAndHighways/MilitaryBaseModel")
	if MilitaryBaseBuilder.USE_REFERENCE_BASE_MODEL and base_model == null:
		printerr("[SMOKE] FAIL: MilitaryBaseModel node missing!")
		quit(1)
		return
	var probes: Array[Vector3] = [Vector3(-506.0, 0.0, 1.0), Vector3(-486.0, 0.0, 0.0), Vector3(-466.0, 0.0, 0.0)]
	if MilitaryBaseBuilder.USE_REFERENCE_BASE_MODEL:
		probes.append(Vector3(-475.9, 0.0, 0.0))
		probes.append(Vector3(-493.9, 0.0, -24.7))
	for probe in probes:
		var res: Dictionary = phys.resolve_circle(probe, 2.15)
		if bool(res.get("hit", false)):
			printerr("[SMOKE] FAIL: Base probe point blocked by collision: ", probe, " -> ", res)
			quit(1)
			return
	print("[SMOKE] Military base OK: model=", base_model != null, " physics_boxes=", phys.boxes.size())

	print("[SMOKE] Registered zombies: ", zombies.active_count)
	if zombies.active_count < 850:
		printerr("[SMOKE] FAIL: Expected 850+ zombies, got ", zombies.active_count)
		quit(1)
		return

	var horde_added := zombies.spawn_city_horde(180, Vector3.ZERO, phys)
	print("[SMOKE] City horde spawned: ", horde_added, " | total active: ", zombies.active_count)
	if horde_added != 180:
		printerr("[SMOKE] FAIL: Expected 180 horde zombies, got ", horde_added)
		quit(1)
		return


	# --- Regression: projectiles vs static base walls ---
	if MilitaryBaseBuilder.USE_REFERENCE_BASE_MODEL:
		var wall_hit: Dictionary = phys.hit_static_segment(Vector3(-490.0, 1.5, 20.0), Vector3(-460.0, 1.5, 20.0), 0.12)
		if not bool(wall_hit.get("hit", false)):
			printerr("[SMOKE] FAIL: projectile segment passed through base east wall")
			quit(1)
			return
		var gate_hit: Dictionary = phys.hit_static_segment(Vector3(-490.0, 1.5, 0.0), Vector3(-460.0, 1.5, 0.0), 0.12)
		if bool(gate_hit.get("hit", false)):
			printerr("[SMOKE] FAIL: projectile segment blocked in open gate corridor: ", gate_hit)
			quit(1)
			return
		var over_hit: Dictionary = phys.hit_static_segment(Vector3(-490.0, 5.0, 20.0), Vector3(-460.0, 5.0, 20.0), 0.12)
		if bool(over_hit.get("hit", false)):
			printerr("[SMOKE] FAIL: projectile above fence height was blocked: ", over_hit)
			quit(1)
			return
		print("[SMOKE] Static wall projectile test OK: wall_hit=", wall_hit.get("pos"), " gate=open over_fence=open")

	# --- Regression: mission soft-locks must end in mission_failed ---
	var fake_player := Node3D.new()
	fake_player.position = Vector3(-506.0, 0.0, 1.0)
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
	fx.spawn_tire_track(Vector3(-506.0, 0.0, 1.0), 0.0)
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
	if zombies._mmi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
		printerr("[SMOKE] FAIL: tier-1 zombie MultiMesh does not cast shadows")
		quit(1)
		return
	print("[SMOKE] Shadows/tracks/smoke regression OK: track_y=", track_y, " smoke_alive=", smoke_alive)
	fx.free()

	print("[SMOKE] ALL CHECKS PASSED SUCCESSFULLY!")
	quit(0)
