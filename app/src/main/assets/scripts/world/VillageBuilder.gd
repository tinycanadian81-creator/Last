extends RefCounted
class_name VillageBuilder

static func build(world_root: Node3D, physics: Node, foliage: Node, effects: Node) -> Dictionary:
	var group := Node3D.new()
	group.name = "VillageBeregovoy"
	world_root.add_child(group)

	var mat_dirt := ProceduralTextures.make_material("dirt", Color.WHITE, 0.92, 0.0, Vector2(18.0, 2.0))
	var mat_asphalt := ExternalAssetLoader.make_road_material("road_main", "asphalt", Vector2(16.0, 1.0), 0.84)
	var mat_log := ProceduralTextures.make_material("wood_log", Color.WHITE, 0.88, 0.02, Vector2(2.0, 1.5))
	var mat_brick := ProceduralTextures.make_material("brick_red", Color.WHITE, 0.85, 0.02, Vector2(2.0, 1.5))
	var mat_ochre := ProceduralTextures.make_material("brick_ochre", Color.WHITE, 0.85, 0.02, Vector2(2.0, 1.5))
	var mat_plaster := ProceduralTextures.make_material("panel_soviet", Color(0.95, 0.92, 0.85), 0.86, 0.02)
	var mat_roofs := [
		ProceduralTextures.make_material("roof_slate", Color.WHITE, 0.82),
		ProceduralTextures.make_material("roof_rust", Color.WHITE, 0.82),
		ProceduralTextures.make_material("roof_green", Color.WHITE, 0.80),
	]
	var mat_water := ProceduralTextures.make_material("water", Color.WHITE, 0.16, 0.15)
	var mat_glass_lit := StandardMaterial3D.new()
	mat_glass_lit.albedo_color = Color(0.96, 0.78, 0.42)
	mat_glass_lit.emission_enabled = true
	mat_glass_lit.emission = Color(0.95, 0.68, 0.25)
	mat_glass_lit.emission_energy_multiplier = 1.4
	var mat_glass_dark := StandardMaterial3D.new()
	mat_glass_dark.albedo_color = Color(0.08, 0.11, 0.15)

	var main_rd := _box(Vector3(156.0, 0.06, 11.5), mat_asphalt, false)
	main_rd.position = Vector3(-282.5, 0.02, 0.0)
	group.add_child(main_rd)
	for lz in [-25.0, 25.0]:
		var lane := _box(Vector3(135.0, 0.05, 5.5), mat_dirt, false)
		lane.position = Vector3(-282.0, 0.015, lz)
		group.add_child(lane)
	for lx in [-328.0, -280.0, -238.0]:
		var cl := _box(Vector3(5.2, 0.05, 62.0), mat_dirt, false)
		cl.position = Vector3(lx, 0.015, 0.0)
		group.add_child(cl)

	var plaza := _box(Vector3(14.0, 0.06, 10.0), ProceduralTextures.make_material("sidewalk", Color.WHITE, 0.88), false)
	plaza.position = Vector3(-272.0, 0.03, -12.5)
	group.add_child(plaza)

	var shop := _box(Vector3(11.0, 3.6, 7.0), mat_brick)
	shop.position = Vector3(-288.0, 1.8, -19.5)
	group.add_child(shop)
	physics.register_box(-288.0, -19.5, 5.6, 3.6)
	var shop_sign := _box(Vector3(5.4, 0.9, 0.16), ProceduralTextures.make_material("sign_magazin", Color.WHITE, 0.6))
	shop_sign.position = Vector3(-288.0, 3.55, -15.9)
	group.add_child(shop_sign)

	var house_defs := [
		[-348, -14, 0], [-348, 15, 1], [-334, -36, 2], [-332, 36, 0],
		[-315, -15, 1], [-314, 14, 2], [-312, -37, 0], [-310, 38, 1],
		[-294, 15, 0], [-292, 38, 2], [-262, -36, 1], [-260, 16, 0],
		[-258, 37, 2], [-248, -16, 0], [-224, -15, 2], [-224, 15, 1],
		[-220, -37, 0], [-218, 36, 1],
	]
	var wall_mats := [mat_log, mat_brick, mat_ochre, mat_plaster]
	for idx in house_defs.size():
		var hd: Array = house_defs[idx]
		var hx: float = float(hd[0])
		var hz: float = float(hd[1])
		var r_idx: int = int(hd[2])
		var w_mat: Material = wall_mats[idx % wall_mats.size()]
		var r_mat: Material = mat_roofs[r_idx % mat_roofs.size()]
		var hw := 8.4 if (idx % 3 == 0) else 7.2
		var hh := 3.3 if (idx % 2 == 0) else 3.8
		var hd_len := 6.6

		var walls := _box(Vector3(hw, hh, hd_len), w_mat)
		walls.position = Vector3(hx, hh * 0.5, hz)
		group.add_child(walls)
		physics.register_box(hx, hz, hw * 0.5 + 0.15, hd_len * 0.5 + 0.15)

		var roof := _make_gable_roof(hw + 0.8, hd_len + 0.9, 1.8, r_mat)
		roof.position = Vector3(hx, hh, hz)
		group.add_child(roof)

		var win_mat := mat_glass_lit if (idx % 3 != 1) else mat_glass_dark
		for wx in [-1.8, 1.8]:
			var win := _box(Vector3(1.1, 1.1, 0.12), win_mat)
			win.position = Vector3(hx + wx, hh * 0.55, hz + hd_len * 0.5 + 0.02)
			group.add_child(win)

		var fence := _box(Vector3(hw + 2.5, 1.0, 0.18), mat_log)
		fence.position = Vector3(hx, 0.5, hz + (4.5 if hz < 0 else -4.5))
		group.add_child(fence)

		if idx % 5 == 2 and effects != null:
			effects.add_ambient_fire(Vector3(hx + 1.5, hh + 0.3, hz), 0.7)

	var m_tractor := StandardMaterial3D.new(); m_tractor.albedo_color = Color(0.14, 0.38, 0.68)
	var trac := _box(Vector3(3.4, 2.0, 1.9), m_tractor)
	trac.position = Vector3(-302.0, 1.1, 9.2)
	group.add_child(trac)
	physics.register_box(-302.0, 9.2, 1.8, 1.1)

	var church := _box(Vector3(8.5, 6.2, 11.0), mat_log)
	church.position = Vector3(-242.0, 3.1, -37.0)
	group.add_child(church)
	var dome := _box(Vector3(3.2, 3.4, 3.2), mat_roofs[2])
	dome.position = Vector3(-242.0, 7.6, -37.0)
	group.add_child(dome)
	physics.register_box(-242.0, -37.0, 4.4, 5.6)

	var tower_col := CylinderMesh.new()
	tower_col.top_radius = 1.6; tower_col.bottom_radius = 2.0; tower_col.height = 11.0
	var tw_mi := MeshInstance3D.new()
	tw_mi.mesh = tower_col
	tw_mi.material_override = mat_brick
	tw_mi.position = Vector3(-344.0, 5.5, -32.0)
	group.add_child(tw_mi)
	physics.register_box(-344.0, -32.0, 2.2, 2.2)

	for pp in [Vector3(-340.0, 0.03, 28.0), Vector3(-216.0, 0.03, -24.0)]:
		var pond := _box(Vector3(12.0, 0.04, 8.5), mat_water, false)
		pond.position = pp
		group.add_child(pond)

	if foliage != null:
		for ti in 26:
			var tx := -352.0 + float(ti) * 5.6
			var tz := -10.5 if (ti % 2 == 0) else 10.5
			if absf(tx + 272.0) < 10.0:
				tz = -28.0
			foliage.add_tree(Vector3(tx, 0.0, tz), ti % 3)

	return {"group": group, "evac_pos": Vector3(-272.0, 0.0, -12.5), "road_meshes": [main_rd]}

static func _make_gable_roof(w: float, d: float, h: float, mat: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw := w * 0.5
	var hd := d * 0.5
	var p1 := Vector3(-hw, 0.0, -hd); var p2 := Vector3(hw, 0.0, -hd)
	var p3 := Vector3(hw, 0.0, hd); var p4 := Vector3(-hw, 0.0, hd)
	var r1 := Vector3(-hw, h, 0.0); var r2 := Vector3(hw, h, 0.0)
	_q(st, p1, p2, r2, r1)
	_q(st, p4, r1, r2, p3)
	_t(st, p1, r1, p4)
	_t(st, p2, p3, r2)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return mi

static func _t(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	st.set_uv(Vector2(a.x * 0.15, a.z * 0.15)); st.add_vertex(a)
	st.set_uv(Vector2(b.x * 0.15, b.z * 0.15)); st.add_vertex(b)
	st.set_uv(Vector2(c.x * 0.15, c.z * 0.15)); st.add_vertex(c)

static func _q(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	_t(st, a, b, c)
	_t(st, a, c, d)

static func _box(sz: Vector3, mat: Material, shadow: bool = true) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = sz
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
