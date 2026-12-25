extends RefCounted
class_name MashgorodokBuilder

# Miniature Mashgorodok (northern Miass) replacing the fictional Beregovoy
# village on the base -> city route. Reference points from photos/maps:
# Prospekt Oktyabrya, the 3-storey Medeo shopping centre (Oktyabrya 7) with
# blue mirrored panels and a big parking lot, the "Byurokrat" park with the
# giant paperclip next to it, and 5/9-storey panel housing quarters.
# The evacuation contract is unchanged: evac_pos stays at (-272, 0, -12.5),
# now the Medeo parking lot where the Ural-4320 loads residents.

const EVAC_POS := Vector3(-272.0, 0.0, -12.5)
const MEDEO_POS := Vector3(-272.0, 0.0, -27.0)

static func build(world_root: Node3D, physics: Node, foliage: Node, effects: Node) -> Dictionary:
	var group := Node3D.new()
	group.name = "Mashgorodok"
	world_root.add_child(group)

	var mat_asphalt := ExternalAssetLoader.make_road_material("road_main", "asphalt", Vector2(18.0, 1.0), 0.84)
	var mat_sidewalk := ProceduralTextures.make_material("sidewalk", Color.WHITE, 0.88)
	var mat_grass := ProceduralTextures.make_material("grass", Color(0.55, 0.62, 0.42), 0.95)
	var panel_cols := [
		Color(0.86, 0.80, 0.70), Color(0.78, 0.74, 0.70), Color(0.82, 0.70, 0.60),
		Color(0.72, 0.76, 0.80), Color(0.88, 0.84, 0.78), Color(0.76, 0.68, 0.58),
	]
	var panel_mats: Array[Material] = []
	for c in panel_cols:
		panel_mats.append(ProceduralTextures.make_material("panel_soviet", c, 0.88, 0.02))
	var mat_roof := ProceduralTextures.make_material("roof_slate", Color(0.72, 0.74, 0.78), 0.9)
	var mat_medeo_blue := StandardMaterial3D.new()
	mat_medeo_blue.albedo_color = Color(0.17, 0.33, 0.49)
	mat_medeo_blue.metallic = 0.55
	mat_medeo_blue.roughness = 0.22
	var mat_medeo_wall := ProceduralTextures.make_material("panel_soviet", Color(0.84, 0.76, 0.64), 0.8, 0.05)
	var mat_glass_dark := StandardMaterial3D.new()
	mat_glass_dark.albedo_color = Color(0.07, 0.10, 0.14)
	mat_glass_dark.metallic = 0.3
	mat_glass_dark.roughness = 0.35
	var mat_blood := StandardMaterial3D.new()
	mat_blood.albedo_texture = ProceduralTextures.get_texture("blood_splatter")
	mat_blood.albedo_color = Color(0.72, 0.10, 0.10, 0.9)
	mat_blood.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_blood.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat_blood.render_priority = 2

	# --- Prospekt Oktyabrya (main route west -> east) + side streets ---
	var main_rd := _box(Vector3(168.0, 0.06, 13.0), mat_asphalt, false)
	main_rd.position = Vector3(-282.0, 0.02, 0.0)
	group.add_child(main_rd)
	for sz in [-8.2, 8.2]:
		var walk := _box(Vector3(168.0, 0.07, 3.2), mat_sidewalk, false)
		walk.position = Vector3(-282.0, 0.03, sz)
		group.add_child(walk)
	# Cross streets: Makeeva (west), Mendeleeva (east), courtyard lanes
	for cx in [-322.0, -248.0]:
		var cross := _box(Vector3(9.0, 0.055, 118.0), mat_asphalt, false)
		cross.position = Vector3(cx, 0.018, 0.0)
		group.add_child(cross)
	for lz in [-46.0, 30.0, 52.0]:
		var lane := _box(Vector3(150.0, 0.05, 5.0), mat_asphalt, false)
		lane.position = Vector3(-284.0, 0.015, lz)
		group.add_child(lane)
	# Lawns between quarters
	for gp in [Vector3(-300.0, 0.01, -44.0), Vector3(-262.0, 0.01, 41.0), Vector3(-332.0, 0.01, 41.0), Vector3(-228.0, 0.01, -44.0)]:
		var lawn := _box(Vector3(38.0, 0.04, 14.0), mat_grass, false)
		lawn.position = gp
		group.add_child(lawn)

	# Entrance sign + street sign
	_add_sign(group, "sign_mashgorodok", Vector3(-356.0, 3.4, -9.5), Vector2(9.0, 1.5), 0.0)
	_add_sign(group, "sign_oktyabrya", Vector3(-248.0, 3.1, 9.8), Vector2(8.0, 1.25), PI)

	# --- Medeo shopping centre (Oktyabrya 7): 3 floors, blue mirrored panels ---
	var medeo := Node3D.new()
	medeo.name = "MedeoMall"
	medeo.position = MEDEO_POS
	group.add_child(medeo)
	var m_body := _box(Vector3(38.0, 10.5, 15.0), mat_medeo_wall)
	m_body.position = Vector3(0.0, 5.25, 0.0)
	medeo.add_child(m_body)
	# Blue mirrored panel bands on the facade (facing the prospekt, +Z)
	for band_y in [2.6, 5.6, 8.6]:
		var band := _box(Vector3(37.4, 2.2, 0.24), mat_medeo_blue)
		band.position = Vector3(0.0, band_y, 7.62)
		medeo.add_child(band)
	for px in [-18.2, -9.1, 0.0, 9.1, 18.2]:
		var pillar := _box(Vector3(0.7, 10.5, 0.3), mat_medeo_wall)
		pillar.position = Vector3(px, 5.25, 7.66)
		medeo.add_child(pillar)
	var mat_medeo_roof := StandardMaterial3D.new()
	mat_medeo_roof.albedo_color = Color(0.88, 0.55, 0.48) # OSM roof:colour lightcoral
	var m_roof := _box(Vector3(39.0, 0.5, 16.0), mat_medeo_roof)
	m_roof.position = Vector3(0.0, 10.75, 0.0)
	medeo.add_child(m_roof)
	# Entrance: dark glass doors, canopy, steps, blood on the glass
	var doors := _box(Vector3(7.0, 3.2, 0.24), mat_glass_dark)
	doors.position = Vector3(0.0, 1.6, 7.68)
	medeo.add_child(doors)
	var canopy := _box(Vector3(9.5, 0.28, 2.6), mat_medeo_blue)
	canopy.position = Vector3(0.0, 3.55, 8.6)
	medeo.add_child(canopy)
	for si in 3:
		var step := _box(Vector3(9.0 - float(si) * 0.8, 0.16, 0.9), mat_sidewalk)
		step.position = Vector3(0.0, 0.08 + float(si) * 0.15, 8.9 - float(si) * 0.55)
		medeo.add_child(step)
	var blood_door := _plane(Vector2(3.4, 2.6), mat_blood)
	blood_door.position = Vector3(-1.6, 1.7, 7.83)
	medeo.add_child(blood_door)
	var blood_wall := _plane(Vector2(4.2, 3.0), mat_blood)
	blood_wall.position = Vector3(11.5, 1.8, 7.78)
	medeo.add_child(blood_wall)
	_add_sign(medeo, "sign_medeo", Vector3(0.0, 10.05, 7.95), Vector2(11.0, 1.5), 0.0)
	physics.register_box(MEDEO_POS.x, MEDEO_POS.z, 19.2, 7.7, 11.0)
	# Parking lot in front of Medeo = evacuation point
	var parking := _box(Vector3(44.0, 0.055, 13.0), mat_asphalt, false)
	parking.position = Vector3(-272.0, 0.025, -13.0)
	group.add_child(parking)
	for lx in range(-292, -251, 5):
		var line := _box(Vector3(0.16, 0.02, 5.2), mat_sidewalk, false)
		line.position = Vector3(float(lx), 0.06, -16.5)
		group.add_child(line)
	if effects != null:
		effects.add_ambient_fire(Vector3(-258.5, 0.4, -18.6), 1.15)
		effects.add_ambient_fire(Vector3(-286.0, 1.2, -19.2), 0.8)

	# --- Byurokrat park: giant paperclip + pencil fence (next to Medeo) ---
	var park := Node3D.new()
	park.name = "ByurokratPark"
	park.position = Vector3(-240.0, 0.0, -22.0)
	group.add_child(park)
	var park_ground := _box(Vector3(15.0, 0.05, 13.0), mat_grass, false)
	park_ground.position = Vector3(0.0, 0.025, 0.0)
	park.add_child(park_ground)
	var mat_clip := StandardMaterial3D.new()
	mat_clip.albedo_color = Color(0.78, 0.80, 0.84)
	mat_clip.metallic = 0.85
	mat_clip.roughness = 0.3
	for loop_i in 2:
		var torus := TorusMesh.new()
		torus.inner_radius = 1.15 - float(loop_i) * 0.42
		torus.outer_radius = 1.5 - float(loop_i) * 0.42
		torus.rings = 24
		torus.ring_segments = 8
		var clip := MeshInstance3D.new()
		clip.mesh = torus
		clip.material_override = mat_clip
		clip.scale = Vector3(1.0, 2.6, 1.0)
		clip.position = Vector3(float(loop_i) * 0.85 - 0.4, 3.6, 0.0)
		clip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		park.add_child(clip)
	var clip_base := _box(Vector3(3.6, 0.5, 2.2), mat_sidewalk)
	clip_base.position = Vector3(0.0, 0.25, 0.0)
	park.add_child(clip_base)
	physics.register_box(-240.0, -22.0, 1.9, 1.2, 7.5)
	# Coloured pencil fence posts
	var pencil_cols := [Color(0.85, 0.25, 0.2), Color(0.95, 0.75, 0.2), Color(0.25, 0.55, 0.9), Color(0.3, 0.75, 0.35), Color(0.9, 0.5, 0.15)]
	var post_mesh := BoxMesh.new()
	post_mesh.size = Vector3(0.22, 1.15, 0.22)
	var post_mat := StandardMaterial3D.new()
	post_mat.vertex_color_use_as_albedo = true
	var posts: Array[Transform3D] = []
	var post_cols: Array[Color] = []
	for px in range(-7, 8):
		posts.append(Transform3D(Basis(), Vector3(float(px), 0.58, 6.2)))
		post_cols.append(pencil_cols[abs(px) % pencil_cols.size()])
		posts.append(Transform3D(Basis(), Vector3(float(px), 0.58, -6.2)))
		post_cols.append(pencil_cols[(abs(px) + 2) % pencil_cols.size()])
	_add_multimesh(park, post_mesh, post_mat, posts, post_cols)

	# --- Panel housing quarters (5 and 9 floors) ---
	# [x, z, length, floors, yaw_deg, colour_idx]
	var houses := [
		[-342, -20, 30, 5, 0, 0], [-342, 20, 30, 5, 0, 1], [-342, -58, 26, 9, 0, 3],
		[-306, 20, 26, 9, 0, 2], [-300, -58, 30, 5, 0, 4], [-306, 62, 30, 5, 0, 0],
		[-272, 20, 30, 5, 0, 5], [-266, -58, 26, 9, 0, 1], [-272, 62, 26, 9, 0, 3],
		[-234, 20, 26, 5, 0, 4], [-228, -58, 30, 5, 0, 2], [-234, 62, 30, 5, 0, 1],
		[-216, -20, 22, 9, 90, 0], [-216, 38, 24, 5, 90, 5],
		[-356, 44, 24, 5, 90, 2], [-356, -44, 24, 9, 90, 4],
	]
	var win_xf: Array[Transform3D] = []
	var win_col: Array[Color] = []
	var balc_xf: Array[Transform3D] = []
	var balc_col: Array[Color] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 1407
	for hd in houses:
		var hx := float(hd[0]); var hz := float(hd[1])
		var hlen := float(hd[2]); var floors := int(hd[3])
		var yaw := deg_to_rad(float(hd[4]))
		var hh := float(floors) * 2.75
		var depth := 9.5
		var house := Node3D.new()
		house.position = Vector3(hx, 0.0, hz)
		house.rotation.y = yaw
		group.add_child(house)
		var walls := _box(Vector3(hlen, hh, depth), panel_mats[int(hd[5]) % panel_mats.size()])
		walls.position = Vector3(0.0, hh * 0.5, 0.0)
		house.add_child(walls)
		var roof := _box(Vector3(hlen + 0.5, 0.45, depth + 0.5), mat_roof)
		roof.position = Vector3(0.0, hh + 0.22, 0.0)
		house.add_child(roof)
		var plinth := _box(Vector3(hlen + 0.2, 0.7, depth + 0.2), mat_sidewalk)
		plinth.position = Vector3(0.0, 0.35, 0.0)
		house.add_child(plinth)
		# Collision AABB (yaw is 0 or 90 deg, so swap extents)
		if absf(sin(yaw)) > 0.5:
			physics.register_box(hx, hz, depth * 0.5 + 0.2, hlen * 0.5 + 0.2, hh)
		else:
			physics.register_box(hx, hz, hlen * 0.5 + 0.2, depth * 0.5 + 0.2, hh)
		# Windows + balconies on both long facades, batched into MultiMeshes
		var cols := int(hlen / 3.1)
		for side in [-1.0, 1.0]:
			for f in floors:
				var wy := 1.7 + float(f) * 2.75
				for c in cols:
					var lx := -hlen * 0.5 + 1.9 + float(c) * 3.1
					var local := Vector3(lx, wy, side * (depth * 0.5 + 0.07))
					var world := house.transform * local
					var basis := Basis(Vector3.UP, yaw + (0.0 if side > 0.0 else PI))
					win_xf.append(Transform3D(basis, world))
					var roll := rng.randf()
					if roll < 0.16:
						win_col.append(Color(1.0, 0.78, 0.42)) # lit
					elif roll < 0.30:
						win_col.append(Color(0.03, 0.03, 0.04)) # broken/black
					else:
						win_col.append(Color(0.16, 0.22, 0.30))
					if f > 0 and c % 2 == 0:
						var blocal := Vector3(lx, wy - 0.75, side * (depth * 0.5 + 0.55))
						balc_xf.append(Transform3D(basis, house.transform * blocal))
						balc_col.append(panel_cols[int(hd[5]) % panel_cols.size()].darkened(0.12))
		# Entrance porch + blood smear near a couple of entrances
		var porch := _box(Vector3(2.4, 2.6, 1.1), mat_sidewalk)
		porch.position = Vector3(0.0, 1.3, depth * 0.5 + 0.55)
		house.add_child(porch)
	var win_mesh := BoxMesh.new()
	win_mesh.size = Vector3(1.15, 1.45, 0.1)
	var win_mat := StandardMaterial3D.new()
	win_mat.vertex_color_use_as_albedo = true
	win_mat.emission_enabled = true
	win_mat.emission = Color(0.55, 0.42, 0.22)
	win_mat.emission_energy_multiplier = 0.35
	_add_multimesh(group, win_mesh, win_mat, win_xf, win_col)
	var balc_mesh := BoxMesh.new()
	balc_mesh.size = Vector3(2.5, 1.05, 1.05)
	var balc_mat := StandardMaterial3D.new()
	balc_mat.vertex_color_use_as_albedo = true
	_add_multimesh(group, balc_mesh, balc_mat, balc_xf, balc_col)

	# Magnit shop in a 1-storey annex + kiosks + bus stop
	var shop := _box(Vector3(16.0, 4.2, 8.0), panel_mats[4])
	shop.position = Vector3(-306.0, 2.1, -20.0)
	group.add_child(shop)
	physics.register_box(-306.0, -20.0, 8.2, 4.2, 4.2)
	_add_sign(group, "sign_magnit", Vector3(-306.0, 3.6, -15.85), Vector2(6.5, 1.3), 0.0)
	for kp in [Vector3(-322.0, 0.0, 11.5), Vector3(-248.0, 0.0, -11.5), Vector3(-356.0, 0.0, 11.5)]:
		var kiosk := _box(Vector3(3.2, 2.6, 2.4), mat_medeo_blue)
		kiosk.position = kp + Vector3(0.0, 1.3, 0.0)
		group.add_child(kiosk)
		physics.register_box(kp.x, kp.z, 1.7, 1.3, 2.6)
	if effects != null:
		effects.add_ambient_fire(Vector3(-322.0, 1.6, 11.5), 0.75)

	# Street lamps along the prospekt (heads only; poles are thin boxes)
	var lamp_mat := StandardMaterial3D.new()
	lamp_mat.albedo_color = Color(1.0, 0.82, 0.5)
	lamp_mat.emission_enabled = true
	lamp_mat.emission = Color(1.0, 0.72, 0.35)
	lamp_mat.emission_energy_multiplier = 1.6
	var pole_mat := StandardMaterial3D.new()
	pole_mat.albedo_color = Color(0.22, 0.24, 0.27)
	for lx in range(-356, -207, 18):
		for lz in [-9.6, 9.6]:
			var pole := _box(Vector3(0.18, 6.4, 0.18), pole_mat)
			pole.position = Vector3(float(lx), 3.2, lz)
			group.add_child(pole)
			var head := _box(Vector3(0.85, 0.22, 0.4), lamp_mat)
			head.position = Vector3(float(lx), 6.45, lz + (0.7 if lz < 0.0 else -0.7))
			group.add_child(head)

	if foliage != null:
		for ti in 34:
			var tx := -358.0 + float(ti) * 4.6
			var tz := -11.8 if (ti % 2 == 0) else 11.8
			if absf(tx + 272.0) < 24.0 and tz < 0.0:
				continue # keep Medeo parking clear
			foliage.add_tree(Vector3(tx, 0.0, tz), ti % 3)
		for tp in [Vector3(-300.0, 0, -44.0), Vector3(-262.0, 0, 41.0), Vector3(-332.0, 0, 41.0), Vector3(-240.0, 0, -30.0), Vector3(-228.0, 0, -44.0)]:
			foliage.add_tree(tp, 1)

	return {"group": group, "evac_pos": EVAC_POS, "medeo_pos": MEDEO_POS,
		"housing_count": houses.size(), "road_meshes": [main_rd]}

static func _add_sign(parent: Node3D, key: String, pos: Vector3, size: Vector2, yaw: float) -> void:
	var sign_mesh := _box(Vector3(size.x, size.y, 0.14),
		ProceduralTextures.make_material(key, Color.WHITE, 0.55), false)
	sign_mesh.position = pos
	sign_mesh.rotation.y = yaw + PI # box +Z face mirrors banner text
	parent.add_child(sign_mesh)

static func _add_multimesh(parent: Node3D, mesh: Mesh, mat: Material,
		xforms: Array[Transform3D], cols: Array[Color]) -> void:
	if xforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
		mm.set_instance_color(i, cols[i])
	mm.custom_aabb = AABB(Vector3(-380.0, -2.0, -90.0), Vector3(220.0, 40.0, 180.0))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)

static func _plane(size: Vector2, mat: Material) -> MeshInstance3D:
	var qm := QuadMesh.new()
	qm.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = qm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

static func _box(sz: Vector3, mat: Material, shadow: bool = true) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = sz
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
