extends RefCounted
class_name AbramsBuilder

static func build() -> Dictionary:
	var root := Node3D.new()
	root.name = "M1A2Abrams_Model"

	var body_pivot := Node3D.new()
	root.add_child(body_pivot)

	var mat_tan := ProceduralTextures.make_material("abrams_desert", Color.WHITE, 0.74, 0.14)
	var mat_dark := StandardMaterial3D.new()
	mat_dark.albedo_color = Color(0.14, 0.14, 0.13)
	mat_dark.roughness = 0.72
	var mat_steel := StandardMaterial3D.new()
	mat_steel.albedo_color = Color(0.24, 0.23, 0.20)
	mat_steel.metallic = 0.65
	mat_steel.roughness = 0.45

	var hull := _box(Vector3(2.90, 0.88, 6.20), mat_tan)
	hull.position = Vector3(0.0, 0.86, 0.0)
	body_pivot.add_child(hull)

	var glacis := _box(Vector3(2.84, 0.44, 1.35), mat_tan)
	glacis.position = Vector3(0.0, 1.02, -3.12)
	glacis.rotation_degrees.x = 22.0
	body_pivot.add_child(glacis)

	for side in [-1.0, 1.0]:
		var track := _box(Vector3(0.58, 0.82, 6.60), mat_dark)
		track.position = Vector3(side * 1.56, 0.44, 0.0)
		body_pivot.add_child(track)
		var skirt := _box(Vector3(0.16, 0.68, 6.30), mat_tan)
		skirt.position = Vector3(side * 1.82, 0.68, 0.0)
		body_pivot.add_child(skirt)

	var turret := Node3D.new()
	turret.position = Vector3(0.0, 1.32, 0.15)
	body_pivot.add_child(turret)

	var t_main := _box(Vector3(2.38, 0.68, 3.20), mat_tan)
	t_main.position = Vector3(0.0, 0.34, 0.25)
	turret.add_child(t_main)
	var t_cheek := _box(Vector3(2.14, 0.56, 1.05), mat_tan)
	t_cheek.position = Vector3(0.0, 0.30, -1.45)
	turret.add_child(t_cheek)

	var gun_pivot := Node3D.new()
	gun_pivot.position = Vector3(0.0, 0.36, -1.65)
	turret.add_child(gun_pivot)

	var barrel_recoil := Node3D.new()
	gun_pivot.add_child(barrel_recoil)

	var barrel := _cyl(0.072, 4.10, mat_tan)
	barrel.rotation_degrees.x = 90.0
	barrel.position = Vector3(0.0, 0.0, -2.05)
	barrel_recoil.add_child(barrel)
	var ev := _cyl(0.115, 0.68, mat_steel)
	ev.rotation_degrees.x = 90.0
	ev.position = Vector3(0.0, 0.0, -1.45)
	barrel_recoil.add_child(ev)

	var mg := _cyl(0.022, 1.05, mat_dark)
	mg.rotation_degrees.x = 90.0
	mg.position = Vector3(0.55, 0.85, -0.75)
	turret.add_child(mg)

	var muzzle := Node3D.new()
	muzzle.position = Vector3(0.0, 0.0, -4.15)
	barrel_recoil.add_child(muzzle)

	var mg_muzzle := Node3D.new()
	mg_muzzle.position = Vector3(0.55, 0.85, -1.30)
	turret.add_child(mg_muzzle)

	var exhausts: Array[Node3D] = []
	for side in [-0.65, 0.65]:
		var ex := Node3D.new()
		ex.position = Vector3(side, 1.15, 3.12)
		body_pivot.add_child(ex)
		exhausts.append(ex)

	return {
		"root": root,
		"body_pivot": body_pivot,
		"turret": turret,
		"gun_pivot": gun_pivot,
		"barrel_recoil": barrel_recoil,
		"muzzle": muzzle,
		"mg_muzzle": mg_muzzle,
		"wheels": [],
		"steer_pivots": [],
		"exhausts": exhausts,
		"seats": [],
	}

static func _box(sz: Vector3, mat: Material) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = sz
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return mi

static func _cyl(r: float, h: float, mat: Material) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = h
	cm.radial_segments = 12
	var mi := MeshInstance3D.new()
	mi.mesh = cm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return mi
