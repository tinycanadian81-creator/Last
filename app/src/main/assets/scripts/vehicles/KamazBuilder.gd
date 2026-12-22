extends RefCounted
class_name KamazBuilder

static func build() -> Dictionary:
	var root := Node3D.new()
	root.name = "KamAZ4310_Model"

	var mat_camo := ProceduralTextures.make_material("ural_camo", Color(0.95, 0.96, 0.92), 0.78, 0.08)
	var mat_tarp := ProceduralTextures.make_material("ural_tarp", Color.WHITE, 0.88, 0.02)
	var mat_dark := StandardMaterial3D.new()
	mat_dark.albedo_color = Color(0.12, 0.13, 0.13)
	var mat_glass := StandardMaterial3D.new()
	mat_glass.albedo_color = Color(0.14, 0.22, 0.28)
	var mat_tire := ProceduralTextures.make_material("tire_tread", Color.WHITE, 0.88, 0.04)

	var chassis := _box(Vector3(1.18, 0.26, 6.75), mat_dark)
	chassis.position = Vector3(0.0, 0.76, 0.0)
	root.add_child(chassis)

	var cab := _box(Vector3(2.38, 1.72, 1.78), mat_camo)
	cab.position = Vector3(0.0, 1.66, -2.32)
	root.add_child(cab)

	var ws := _box(Vector3(2.12, 0.56, 0.08), mat_glass)
	ws.position = Vector3(0.0, 2.02, -3.22)
	root.add_child(ws)

	var bed := _box(Vector3(2.42, 0.56, 4.10), mat_camo)
	bed.position = Vector3(0.0, 1.32, 1.15)
	root.add_child(bed)

	var tarp := _box(Vector3(2.44, 1.36, 4.08), mat_tarp)
	tarp.position = Vector3(0.0, 2.26, 1.15)
	root.add_child(tarp)

	var wheels: Array[Node3D] = []
	for wz in [-2.18, 0.75, 2.15]:
		for side in [-1.0, 1.0]:
			var spin := Node3D.new()
			spin.position = Vector3(side * 1.12, 0.58, wz)
			root.add_child(spin)
			var tm := CylinderMesh.new()
			tm.top_radius = 0.58
			tm.bottom_radius = 0.58
			tm.height = 0.36
			tm.radial_segments = 14
			var tmi := MeshInstance3D.new()
			tmi.mesh = tm
			tmi.material_override = mat_tire
			tmi.rotation_degrees.z = 90.0
			spin.add_child(tmi)
			wheels.append(spin)

	return {"root": root, "wheels": wheels}

static func _box(sz: Vector3, mat: Material) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = sz
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return mi
