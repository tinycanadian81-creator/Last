extends RefCounted
class_name PhysicalProps

static func populate(parent: Node3D, physics: Node) -> void:
	var group := Node3D.new()
	group.name = "CityPropsAndCorpses"
	parent.add_child(group)

	var m_conc := ProceduralTextures.make_material("panel_concrete", Color.WHITE, 0.88)
	var m_dark := StandardMaterial3D.new(); m_dark.albedo_color = Color(0.16, 0.17, 0.19); m_dark.metallic = 0.5
	var m_lamp := StandardMaterial3D.new(); m_lamp.albedo_color = Color(1.0, 0.86, 0.55); m_lamp.emission_enabled = true; m_lamp.emission = Color(1.0, 0.80, 0.44); m_lamp.emission_energy_multiplier = 2.0
	var m_dial := ProceduralTextures.make_material("clock_dial", Color.WHITE, 0.5)
	var m_blood := ProceduralTextures.make_material("blood_splatter", Color.WHITE, 0.9, 0.0)
	m_blood.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	var stele_base := _box(Vector3(3.2, 0.9, 3.2), m_conc); stele_base.position = Vector3(-16.0, 0.45, 24.0); group.add_child(stele_base)
	var stele_col := _box(Vector3(1.1, 6.2, 1.1), m_conc); stele_col.position = Vector3(-16.0, 3.6, 24.0); group.add_child(stele_col)
	physics.register_prop_circle(-16.0, 24.0, 1.8)

	var clk_pole := _box(Vector3(0.45, 4.2, 0.45), m_dark); clk_pole.position = Vector3(16.0, 2.1, 16.0); group.add_child(clk_pole)
	var clk_head := _box(Vector3(1.3, 1.3, 0.45), m_dial); clk_head.position = Vector3(16.0, 4.5, 16.0); group.add_child(clk_head)
	physics.register_prop_circle(16.0, 16.0, 0.8)

	var pole_xs := [-455, -425, -395, -340, -305, -265, -230, -190, -135, -100, -72, -32, 32, 72, 100, 135]
	for px in pole_xs:
		for sz in [-7.6, 7.6]:
			var pole := _box(Vector3(0.22, 6.2, 0.22), m_dark, false)
			pole.position = Vector3(float(px), 3.1, sz)
			group.add_child(pole)
			var arm := _box(Vector3(0.18, 0.14, 1.6), m_dark, false)
			arm.position = Vector3(float(px), 6.1, sz - (0.7 if sz > 0 else -0.7))
			group.add_child(arm)
			var bulb := _box(Vector3(0.32, 0.14, 0.55), m_lamp, false)
			bulb.position = Vector3(float(px), 6.0, sz - (1.3 if sz > 0 else -1.3))
			bulb.visibility_range_end = 135.0
			group.add_child(bulb)

	var m_corpse := StandardMaterial3D.new(); m_corpse.albedo_color = Color(0.28, 0.30, 0.26); m_corpse.roughness = 0.92
	var m_uniform := StandardMaterial3D.new(); m_uniform.albedo_color = Color(0.24, 0.29, 0.20); m_uniform.roughness = 0.9
	var corpse_pts := [
		Vector3(-440, 0, -5.2), Vector3(-415, 0, 5.4), Vector3(-370, 0, 5.0),
		Vector3(-335, 0, -4.8), Vector3(-290, 0, -5.2), Vector3(-250, 0, 5.0),
		Vector3(-190, 0, 5.2), Vector3(-165, 0, 5.0),
		Vector3(-130, 0, -5.4), Vector3(-102, 0, 5.6), Vector3(-74, 0, -5.5),
		Vector3(-42, 0, 5.2), Vector3(-18, 0, -5.8), Vector3(12, 0, -5.5),
		Vector3(26, 0, 5.4), Vector3(44, 0, -5.3), Vector3(76, 0, 5.2),
		Vector3(106, 0, -5.1), Vector3(-58, 0, 20.0), Vector3(60, 0, -24.0)
	]
	for ci in corpse_pts.size():
		var cp: Vector3 = corpse_pts[ci]
		var body := _box(Vector3(0.55, 0.22, 1.55), m_uniform if (ci % 3 == 0) else m_corpse, false)
		body.position = Vector3(cp.x, 0.11, cp.z)
		body.rotation.y = float(ci) * 1.15
		body.visibility_range_end = 125.0
		group.add_child(body)

		var decal := QuadMesh.new(); decal.size = Vector2(2.2, 2.2)
		var dmi := MeshInstance3D.new(); dmi.mesh = decal; dmi.material_override = m_blood
		dmi.rotation_degrees.x = -90.0
		dmi.position = Vector3(cp.x, 0.045, cp.z)
		dmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		dmi.visibility_range_end = 120.0
		group.add_child(dmi)

	_spawn_destructibles(group, physics)

static func _spawn_destructibles(group: Node3D, physics: Node) -> void:
	var m_wood := ProceduralTextures.make_material("wood_log", Color(0.95, 0.82, 0.62), 0.85)
	var m_wood_band := StandardMaterial3D.new(); m_wood_band.albedo_color = Color(0.24, 0.16, 0.10); m_wood_band.roughness = 0.88
	var m_barrel := StandardMaterial3D.new(); m_barrel.albedo_color = Color(0.76, 0.16, 0.12); m_barrel.roughness = 0.45; m_barrel.metallic = 0.35
	var m_ammo := StandardMaterial3D.new(); m_ammo.albedo_color = Color(0.22, 0.48, 0.22); m_ammo.roughness = 0.52; m_ammo.metallic = 0.22
	var m_ammo_glow := StandardMaterial3D.new(); m_ammo_glow.albedo_color = Color(0.98, 0.82, 0.24); m_ammo_glow.emission_enabled = true; m_ammo_glow.emission = Color(0.98, 0.78, 0.18); m_ammo_glow.emission_energy_multiplier = 1.6

	# Wooden destructible crates across base exit, highway, village & Miass
	var crate_pts := [
		Vector3(-456, 0, -2.5), Vector3(-456, 0, 2.5), Vector3(-448, 0, 0.0),
		Vector3(-432, 0, -4.2), Vector3(-430, 0, -2.8), Vector3(-406, 0, 3.8),
		Vector3(-384, 0, -1.8), Vector3(-362, 0, 2.2), Vector3(-348, 0, -3.2),
		Vector3(-326, 0, 1.4), Vector3(-308, 0, -3.6), Vector3(-286, 0, 3.2),
		Vector3(-264, 0, -1.2), Vector3(-242, 0, 2.4), Vector3(-218, 0, -2.6),
		Vector3(-202, 0, 1.2), Vector3(-176, 0, -2.2), Vector3(-140, 0, 1.6),
		Vector3(-114, 0, -1.8), Vector3(-84, 0, 2.2), Vector3(-52, 0, -2.0),
		Vector3(-28, 0, 1.8), Vector3(0, 0, 2.5), Vector3(18, 0, -2.2),
		Vector3(48, 0, 1.5), Vector3(72, 0, -1.8), Vector3(98, 0, 2.4),
		Vector3(122, 0, -1.5), Vector3(-42, 0, -14.0), Vector3(25, 0, -14.0), Vector3(-652, 0, -64), Vector3(-650.5, 0, -65.5), Vector3(-658, 0, -72), Vector3(-700, 0, -78), Vector3(-272, 0, -18),
		Vector3(-42, 0, 14.0), Vector3(25, 0, 14.0),
	]
	for ci in crate_pts.size():
		var cp: Vector3 = crate_pts[ci]
		var n := Node3D.new()
		n.position = cp
		n.rotation.y = float(ci) * 0.45
		group.add_child(n)
		var cb := _box(Vector3(1.25, 1.05, 1.25), m_wood)
		cb.position = Vector3(0.0, 0.525, 0.0)
		n.add_child(cb)
		var band := _box(Vector3(1.30, 0.14, 1.30), m_wood_band, false)
		band.position = Vector3(0.0, 0.525, 0.0)
		n.add_child(band)
		physics.register_crate(cp.x, cp.z, 0.78, n, "wood", 22.0)

	# Explosive red fuel barrels next to cars & horde zones
	var barrel_pts := [
		Vector3(-424, 0, 3.6), Vector3(-388, 0, -4.0), Vector3(-312, 0, 3.4),
		Vector3(-244, 0, -3.5), Vector3(-164, 0, 3.4), Vector3(-108, 0, 3.2),
		Vector3(-70, 0, -3.8), Vector3(-36, 0, 3.8), Vector3(14, 0, -3.8),
		Vector3(52, 0, 3.5), Vector3(104, 0, -3.6), Vector3(-38, 0, 12.0),
		Vector3(25, 0, -14.0), Vector3(-652, 0, -64), Vector3(-650.5, 0, -65.5), Vector3(-658, 0, -72), Vector3(-700, 0, -78), Vector3(-272, 0, -18),
	]
	for bp in barrel_pts:
		var bn := Node3D.new()
		bn.position = bp
		group.add_child(bn)
		var cyl := CylinderMesh.new(); cyl.top_radius = 0.44; cyl.bottom_radius = 0.44; cyl.height = 1.15; cyl.radial_segments = 12
		var bmi := MeshInstance3D.new(); bmi.mesh = cyl; bmi.material_override = m_barrel
		bmi.position = Vector3(0.0, 0.575, 0.0)
		bn.add_child(bmi)
		physics.register_crate(bp.x, bp.z, 0.62, bn, "barrel", 18.0)

	# Military ammo supply crates (refill finite cannon shells when driven over!)
	var ammo_pts := [
		Vector3(-1366.0, 0, 4.5), Vector3(-400, 0, -2.0), Vector3(-330, 0, 0.5),
		Vector3(-270, 0, -4.2), Vector3(-190, 0, -0.5), Vector3(-118, 0, 0.0),
		Vector3(-48, 0, 0.8), Vector3(4, 0, -4.8), Vector3(62, 0, 0.2),
		Vector3(106, 0, -2.8), Vector3(82, 0, 7.0),
	]
	for ap in ammo_pts:
		var an := Node3D.new()
		an.position = ap
		group.add_child(an)
		var ab := _box(Vector3(1.5, 0.85, 1.0), m_ammo)
		ab.position = Vector3(0.0, 0.425, 0.0)
		an.add_child(ab)
		var stripe := _box(Vector3(1.56, 0.20, 0.26), m_ammo_glow, false)
		stripe.position = Vector3(0.0, 0.86, 0.0)
		an.add_child(stripe)
		physics.register_crate(ap.x, ap.z, 1.15, an, "ammo", 999.0)

static func _box(sz: Vector3, mat: Material, shadow: bool = true) -> MeshInstance3D:
	var bm := BoxMesh.new(); bm.size = sz
	var mi := MeshInstance3D.new(); mi.mesh = bm; mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
