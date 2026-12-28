extends RefCounted
class_name Ural4320Builder

static func build() -> Dictionary:
	var root := Node3D.new()
	root.name = "Ural4320_Model"

	var body_pivot := Node3D.new()
	root.add_child(body_pivot)

	var mat_camo := ProceduralTextures.make_material("ural_camo", Color.WHITE, 0.78, 0.08)
	var mat_tarp := ProceduralTextures.make_material("ural_tarp", Color.WHITE, 0.88, 0.02, Vector2(1.4, 1.0))
	var mat_dark := StandardMaterial3D.new()
	mat_dark.albedo_color = Color(0.12, 0.13, 0.12)
	mat_dark.roughness = 0.7
	var mat_glass := StandardMaterial3D.new()
	mat_glass.albedo_color = Color(0.14, 0.22, 0.27)
	mat_glass.roughness = 0.18
	var mat_tire := ProceduralTextures.make_material("tire_tread", Color.WHITE, 0.88, 0.04, Vector2(2.0, 2.0))
	var mat_amber := StandardMaterial3D.new()
	mat_amber.albedo_color = Color(0.95, 0.56, 0.12)
	mat_amber.emission_enabled = true
	mat_amber.emission = Color(0.95, 0.56, 0.12)
	mat_amber.emission_energy_multiplier = 1.6

	var chassis := _box(Vector3(1.12, 0.26, 6.95), mat_dark)
	chassis.position = Vector3(0.0, 0.76, 0.25)
	body_pivot.add_child(chassis)

	var bumper := _box(Vector3(2.38, 0.24, 0.28), mat_dark)
	bumper.position = Vector3(0.0, 0.82, -3.28)
	body_pivot.add_child(bumper)

	var hood := _box(Vector3(1.86, 0.76, 1.56), mat_camo)
	hood.position = Vector3(0.0, 1.38, -2.35)
	body_pivot.add_child(hood)

	var grille := _box(Vector3(1.42, 0.62, 0.08), mat_dark)
	grille.position = Vector3(0.0, 1.36, -3.14)
	body_pivot.add_child(grille)

	for side in [-1.0, 1.0]:
		var fender := _box(Vector3(0.42, 0.22, 1.48), mat_camo)
		fender.position = Vector3(side * 1.04, 1.18, -2.32)
		body_pivot.add_child(fender)
		var hl := _box(Vector3(0.18, 0.14, 0.10), mat_amber)
		hl.position = Vector3(side * 0.96, 1.24, -3.10)
		body_pivot.add_child(hl)

	var cab := _box(Vector3(2.26, 1.22, 1.48), mat_camo)
	cab.position = Vector3(0.0, 1.72, -0.94)
	body_pivot.add_child(cab)

	var windshield := _box(Vector3(1.94, 0.44, 0.08), mat_glass)
	windshield.position = Vector3(0.0, 2.02, -1.68)
	body_pivot.add_child(windshield)

	for ax in [-0.36, 0.0, 0.36]:
		var roof_l := _box(Vector3(0.08, 0.07, 0.08), mat_amber)
		roof_l.position = Vector3(ax, 2.36, -1.55)
		body_pivot.add_child(roof_l)

	var bed := _box(Vector3(2.38, 0.56, 3.85), mat_camo)
	bed.position = Vector3(0.0, 1.34, 1.78)
	body_pivot.add_child(bed)

	var tarp := _box(Vector3(2.40, 1.32, 3.82), mat_tarp)
	tarp.position = Vector3(0.0, 2.26, 1.78)
	body_pivot.add_child(tarp)

	var tarp_arch := CylinderMesh.new()
	tarp_arch.top_radius = 1.20
	tarp_arch.bottom_radius = 1.20
	tarp_arch.height = 3.80
	tarp_arch.radial_segments = 12
	var tarp_top := MeshInstance3D.new()
	tarp_top.mesh = tarp_arch
	tarp_top.material_override = mat_tarp
	tarp_top.rotation_degrees.x = 90.0
	tarp_top.scale = Vector3(1.0, 1.0, 0.45)
	tarp_top.position = Vector3(0.0, 2.86, 1.78)
	body_pivot.add_child(tarp_top)

	var tailgate := Node3D.new()
	tailgate.position = Vector3(0.0, 1.06, 3.70)
	body_pivot.add_child(tailgate)
	var tg_mesh := _box(Vector3(2.34, 0.54, 0.10), mat_camo)
	tg_mesh.position = Vector3(0.0, 0.27, 0.0)
	tailgate.add_child(tg_mesh)

	var wheels: Array[Node3D] = []
	for wz in [-2.22, 1.02, 2.48]:
		for side in [-1.0, 1.0]:
			var spin := Node3D.new()
			spin.position = Vector3(side * 1.10, 0.60, wz)
			root.add_child(spin)
			var tm := CylinderMesh.new()
			tm.top_radius = 0.60
			tm.bottom_radius = 0.60
			tm.height = 0.36
			tm.radial_segments = 14
			var tmi := MeshInstance3D.new()
			tmi.mesh = tm
			tmi.material_override = mat_tire
			tmi.rotation_degrees.z = 90.0
			spin.add_child(tmi)
			wheels.append(spin)

	var exhaust := Node3D.new()
	exhaust.name = "Exhaust"
	exhaust.position = Vector3(-0.95, 0.62, 2.9)
	body_pivot.add_child(exhaust)

	for ch in body_pivot.get_children():
		(ch as Node3D).visible = false
	var truck := MilitaryBaseModel.duplicate_reference_node("Truck_1")
	if truck != null:
		truck.transform = Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
		body_pivot.add_child(truck)
	return {
		"root": root,
		"body_pivot": body_pivot,
		"tailgate": tailgate,
		"wheels": wheels,
		"exhaust": exhaust,
	}

static func _box(sz: Vector3, mat: Material) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = sz
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return mi
