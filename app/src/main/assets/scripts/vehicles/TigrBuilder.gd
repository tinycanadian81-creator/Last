extends RefCounted
class_name TigrBuilder

static func build(variant: String = "gun_support") -> Dictionary:
	var root := Node3D.new()
	root.name = "GAZ_Tigr_" + variant

	var body_pivot := Node3D.new()
	body_pivot.name = "BodyPivot"
	root.add_child(body_pivot)

	var mat_camo := ProceduralTextures.make_material("tigr_pixel", Color(0.95, 0.96, 0.92), 0.78, 0.10, Vector2(1.4, 1.4))
	var mat_dark := StandardMaterial3D.new()
	mat_dark.albedo_color = Color(0.11, 0.12, 0.11)
	mat_dark.roughness = 0.65
	mat_dark.metallic = 0.45

	var mat_glass := StandardMaterial3D.new()
	mat_glass.albedo_color = Color(0.12, 0.19, 0.24)
	mat_glass.roughness = 0.15
	mat_glass.metallic = 0.55

	var mat_steel := StandardMaterial3D.new()
	mat_steel.albedo_color = Color(0.24, 0.25, 0.24)
	mat_steel.roughness = 0.45
	mat_steel.metallic = 0.72

	var mat_vz := ProceduralTextures.make_material("tigr_vz", Color.WHITE, 0.70, 0.05)
	var mat_tire := ProceduralTextures.make_material("tire_tread", Color.WHITE, 0.88, 0.04, Vector2(2.0, 2.0))
	var mat_rim := StandardMaterial3D.new()
	mat_rim.albedo_color = Color(0.24, 0.28, 0.18)
	mat_rim.roughness = 0.68

	var mat_lamp := StandardMaterial3D.new()
	mat_lamp.albedo_color = Color(1.0, 0.96, 0.80)
	mat_lamp.emission_enabled = true
	mat_lamp.emission = Color(1.0, 0.92, 0.68)
	mat_lamp.emission_energy_multiplier = 2.1

	var lower := _box(Vector3(2.14, 0.48, 4.65), mat_dark)
	lower.position = Vector3(0.0, 0.72, 0.05)
	body_pivot.add_child(lower)

	var cabin := _box(Vector3(2.18, 0.98, 3.25), mat_camo)
	cabin.position = Vector3(0.0, 1.42, 0.78)
	body_pivot.add_child(cabin)

	var hood := _box(Vector3(2.12, 0.58, 1.56), mat_camo)
	hood.position = Vector3(0.0, 1.20, -1.62)
	body_pivot.add_child(hood)

	var hood_scoop := _box(Vector3(1.12, 0.09, 0.92), mat_camo)
	hood_scoop.position = Vector3(0.0, 1.51, -1.60)
	body_pivot.add_child(hood_scoop)

	var bumper := _box(Vector3(2.26, 0.22, 0.34), mat_dark)
	bumper.position = Vector3(0.0, 0.78, -2.44)
	body_pivot.add_child(bumper)

	var grille_frame := _box(Vector3(1.36, 0.52, 0.14), mat_dark)
	grille_frame.position = Vector3(0.0, 1.18, -2.42)
	body_pivot.add_child(grille_frame)
	for gx in [-0.42, -0.21, 0.0, 0.21, 0.42]:
		var bar := _box(Vector3(0.04, 0.46, 0.18), mat_steel)
		bar.position = Vector3(gx, 1.18, -2.44)
		body_pivot.add_child(bar)

	for bx in [-0.95, 0.0, 0.95]:
		var post := _box(Vector3(0.06, 0.52, 0.06), mat_dark)
		post.position = Vector3(bx, 1.10, -2.56)
		body_pivot.add_child(post)
	var top_bar := _box(Vector3(2.12, 0.05, 0.06), mat_dark)
	top_bar.position = Vector3(0.0, 1.35, -2.56)
	body_pivot.add_child(top_bar)

	for side in [-1.0, 1.0]:
		var hl := _box(Vector3(0.18, 0.16, 0.08), mat_lamp)
		hl.position = Vector3(side * 0.84, 1.14, -2.42)
		body_pivot.add_child(hl)
		for wz in [-1.42, 1.42]:
			var flare := _box(Vector3(0.16, 0.14, 1.16), mat_camo)
			flare.position = Vector3(side * 1.14, 1.08, wz)
			body_pivot.add_child(flare)
		var m := _box(Vector3(0.08, 0.24, 0.12), mat_dark)
		m.position = Vector3(side * 1.24, 1.68, -0.78)
		body_pivot.add_child(m)
		var win_f := _box(Vector3(0.04, 0.34, 0.62), mat_glass)
		win_f.position = Vector3(side * 1.10, 1.68, -0.35)
		body_pivot.add_child(win_f)
		var win_r := _box(Vector3(0.04, 0.28, 0.56), mat_glass)
		win_r.position = Vector3(side * 1.10, 1.68, 1.32)
		body_pivot.add_child(win_r)
		var vz := _box(Vector3(0.02, 0.30, 0.42), mat_vz)
		vz.position = Vector3(side * 1.11, 1.22, -0.38)
		body_pivot.add_child(vz)

	for wx in [-0.46, 0.46]:
		var ws := _box(Vector3(0.78, 0.42, 0.08), mat_glass)
		ws.position = Vector3(wx, 1.68, -0.84)
		ws.rotation_degrees.x = -16.0
		body_pivot.add_child(ws)

	var snorkel := _cyl(0.065, 0.92, mat_dark)
	snorkel.position = Vector3(1.12, 1.54, -0.86)
	body_pivot.add_child(snorkel)

	var spare := CylinderMesh.new()
	spare.top_radius = 0.50
	spare.bottom_radius = 0.50
	spare.height = 0.28
	spare.radial_segments = 14
	var spare_mi := MeshInstance3D.new()
	spare_mi.mesh = spare
	spare_mi.material_override = mat_tire
	spare_mi.rotation_degrees.x = 90.0
	spare_mi.position = Vector3(-0.36, 1.24, 2.52)
	body_pivot.add_child(spare_mi)

	var jerry := _box(Vector3(0.18, 0.42, 0.32), mat_camo)
	jerry.position = Vector3(0.68, 1.18, 2.48)
	body_pivot.add_child(jerry)

	var exhaust := Node3D.new()
	exhaust.position = Vector3(-0.92, 0.62, 2.42)
	body_pivot.add_child(exhaust)

	var turret: Node3D = null
	var gun_pivot: Node3D = null
	var muzzle: Node3D = null

	if variant == "gun_support":
		turret = Node3D.new()
		turret.name = "KordTurret"
		turret.position = Vector3(0.0, 1.92, 0.28)
		body_pivot.add_child(turret)

		var ring := _cyl(0.46, 0.14, mat_dark)
		ring.position = Vector3(0.0, 0.06, 0.0)
		turret.add_child(ring)

		var lid := _box(Vector3(0.68, 0.06, 0.68), mat_camo)
		lid.position = Vector3(0.0, 0.34, 0.48)
		lid.rotation_degrees.x = -68.0
		turret.add_child(lid)

		var shield := _box(Vector3(0.76, 0.40, 0.06), mat_camo)
		shield.position = Vector3(0.0, 0.34, -0.36)
		turret.add_child(shield)

		var gunner_torso := _box(Vector3(0.36, 0.44, 0.24), mat_camo)
		gunner_torso.position = Vector3(0.0, 0.32, 0.08)
		turret.add_child(gunner_torso)
		var gunner_head := _box(Vector3(0.24, 0.24, 0.24), mat_dark)
		gunner_head.position = Vector3(0.0, 0.66, 0.06)
		turret.add_child(gunner_head)

		gun_pivot = Node3D.new()
		gun_pivot.position = Vector3(0.0, 0.50, -0.38)
		turret.add_child(gun_pivot)

		var receiver := _box(Vector3(0.14, 0.16, 0.58), mat_dark)
		gun_pivot.add_child(receiver)
		var barrel := _cyl(0.024, 1.18, mat_steel)
		barrel.rotation_degrees.x = 90.0
		barrel.position = Vector3(0.0, 0.02, -0.78)
		gun_pivot.add_child(barrel)
		var ammo_box := _box(Vector3(0.18, 0.18, 0.24), mat_camo)
		ammo_box.position = Vector3(0.20, 0.0, -0.04)
		gun_pivot.add_child(ammo_box)

		muzzle = Node3D.new()
		muzzle.position = Vector3(0.0, 0.02, -1.42)
		gun_pivot.add_child(muzzle)
	else:
		var pod := _box(Vector3(1.16, 0.24, 1.38), mat_camo)
		pod.position = Vector3(0.0, 2.02, 0.58)
		body_pivot.add_child(pod)
		for ax in [-0.72, 0.72]:
			var whip := _cyl(0.014, 2.35, mat_dark)
			whip.position = Vector3(ax, 3.06, 1.56)
			whip.rotation_degrees.x = 6.0
			body_pivot.add_child(whip)

	var wheels: Array[Node3D] = []
	var steer_pivots: Array[Node3D] = []
	for wz in [-1.42, 1.42]:
		for side in [-1.0, 1.0]:
			var steer := Node3D.new()
			steer.position = Vector3(side * 1.06, 0.56, wz)
			root.add_child(steer)
			var spin := Node3D.new()
			steer.add_child(spin)

			var tm := CylinderMesh.new()
			tm.top_radius = 0.56
			tm.bottom_radius = 0.56
			tm.height = 0.34
			tm.radial_segments = 16
			var tmi := MeshInstance3D.new()
			tmi.mesh = tm
			tmi.material_override = mat_tire
			tmi.rotation_degrees.z = 90.0
			spin.add_child(tmi)

			var rm := CylinderMesh.new()
			rm.top_radius = 0.30
			rm.bottom_radius = 0.30
			rm.height = 0.36
			rm.radial_segments = 10
			var rmi := MeshInstance3D.new()
			rmi.mesh = rm
			rmi.material_override = mat_rim
			rmi.rotation_degrees.z = 90.0
			spin.add_child(rmi)

			wheels.append(spin)
			if wz < 0.0:
				steer_pivots.append(steer)

	# GLB Tigr body (Sasha's model), procedural turret/wheels kept for anim.
	for ch in body_pivot.get_children():
		if ch != turret:
			(ch as Node3D).visible = false
	if turret != null:
		var gunner_scene: PackedScene = load("res://models/soldier2/rifleman.glb")
		if gunner_scene != null:
			var gunner := gunner_scene.instantiate() as Node3D
			gunner.scale = Vector3.ONE * 0.01
			gunner.position = Vector3(0.0, -1.05, 0.15)
			turret.add_child(gunner)
	var glb_scene: PackedScene = load("res://models/tigr/tigr.glb")
	if glb_scene != null:
		var glb := glb_scene.instantiate() as Node3D
		glb.scale = Vector3.ONE * 0.016
		glb.rotation_degrees = Vector3(90.0, 0.0, 180.0)
		glb.position = Vector3(-1.28, 1.44, -0.1)
		body_pivot.add_child(glb)
	return {
		"root": root,
		"body_pivot": body_pivot,
		"turret": turret,
		"gun_pivot": gun_pivot,
		"muzzle": muzzle,
		"wheels": wheels,
		"steer_pivots": steer_pivots,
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

static func _cyl(r: float, h: float, mat: Material) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = h
	cm.radial_segments = 10
	var mi := MeshInstance3D.new()
	mi.mesh = cm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return mi
