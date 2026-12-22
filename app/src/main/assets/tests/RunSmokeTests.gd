extends SceneTree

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

	print("[SMOKE] ALL CHECKS PASSED SUCCESSFULLY!")
	quit(0)
