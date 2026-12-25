extends RefCounted
class_name VehicleWreckSystem

static func spawn_all(parent: Node3D, physics: Node, effects: Node) -> Array[Node3D]:
	var group := Node3D.new()
	group.name = "VehicleWrecks"
	parent.add_child(group)

	var out: Array[Node3D] = []
	var paints := [
		Color(0.84, 0.36, 0.32), Color(0.55, 0.68, 0.88),
		Color(0.92, 0.92, 0.90), Color(0.66, 0.74, 0.62),
		Color(0.50, 0.56, 0.66), Color(0.88, 0.76, 0.42)
	]

	var hw_pts := [
		[-442, -3.2, 0.4, true], [-418, 3.4, -0.5, false], [-392, -3.0, 2.7, true],
		[-372, 3.2, 0.2, false], [-194, 3.2, 0.7, true], [-182, -3.5, -2.5, false],
		[-169, 3.1, 1.1, true], [-156, -2.8, 0.3, false], [-146, 3.5, -0.8, false]
	]
	for i in hw_pts.size():
		var p: Array = hw_pts[i]
		out.append(_spawn_car(group, physics, effects, Vector3(p[0], 0.0, p[1]), p[2], paints[i % paints.size()], p[3], i % 4 == 0, i % 2))

	var vil_pts := [
		[-338, -2.5, 0.5, true], [-318, 2.8, -1.9, false], [-292, -3.1, 0.2, false],
		[-252, 2.7, 2.8, true], [-230, -2.4, -0.6, false]
	]
	for i in vil_pts.size():
		var p: Array = vil_pts[i]
		out.append(_spawn_car(group, physics, effects, Vector3(p[0], 0.0, p[1]), p[2], paints[(i + 2) % paints.size()], p[3], false, (i + 1) % 2))

	var city_pts := [
		[-132, -3.5, 0.3, true], [-122, 3.6, -2.6, true], [-104, -3.2, 0.9, false], [-94, 3.4, 2.8, true],
		[-76, -3.6, -0.4, true], [-64, 18.0, 1.4, true], [-58, -18.0, 1.7, false], [-44, 3.4, -0.7, true],
		[-22, -3.6, 2.4, true], [-12, 3.8, 0.5, false], [10, -3.5, -1.1, true], [24, 3.4, 2.9, true],
		[42, -3.6, 0.2, true], [56, 18.0, 1.5, false], [64, -22.0, -1.6, true], [72, -3.6, 0.7, true],
		[104, 3.4, 2.3, false], [110, 18.0, 1.3, true], [116, -24.0, -1.4, false], [128, -3.4, -0.5, true],
		[-42, -34.0, 1.6, false], [25, -34.0, -1.5, true], [-42, 38.0, 1.4, false], [25, 38.0, -1.7, false]
	]
	for i in city_pts.size():
		var p: Array = city_pts[i]
		out.append(_spawn_car(group, physics, effects, Vector3(p[0], 0.0, p[1]), p[2], paints[(i + 1) % paints.size()], p[3], i % 3 == 0, i % 2))

	return out

static func _spawn_car(parent: Node3D, physics: Node, effects: Node, pos: Vector3, yaw: float, paint: Color, burning: bool, police: bool, model_idx: int) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	n.rotation.y = yaw
	parent.add_child(n)

	var glb_path := "res://models/external/sedan1.glb" if model_idx == 0 else "res://models/external/sedan2.glb"
	var car_model := ExternalAssetLoader.instantiate_normalized(glb_path, 4.55, "max_xz", true, 0.0)
	if car_model != null:
		n.add_child(car_model)
		if burning:
			ExternalAssetLoader.tint_meshes(car_model, Color(0.75, 0.70, 0.68), 0.25)
		elif not police:
			ExternalAssetLoader.tint_meshes(car_model, paint, 0.0)
		if police:
			var m_blue := StandardMaterial3D.new()
			m_blue.albedo_color = Color(0.14, 0.42, 0.96)
			m_blue.emission_enabled = true
			m_blue.emission = Color(0.14, 0.42, 0.96)
			m_blue.emission_energy_multiplier = 2.0
			var bar := _box(Vector3(0.95, 0.16, 0.26), m_blue)
			bar.position = Vector3(0.0, 1.56, 0.0)
			n.add_child(bar)
	else:
		# Graceful fallback if GLB fails to load
		var col := Color(0.78, 0.80, 0.84) if police else (paint.darkened(0.25) if burning else paint)
		var m_body := StandardMaterial3D.new(); m_body.albedo_color = col; m_body.roughness = 0.78; m_body.metallic = 0.22
		var m_dark := StandardMaterial3D.new(); m_dark.albedo_color = Color(0.10, 0.11, 0.12); m_dark.roughness = 0.85
		var m_glass := StandardMaterial3D.new(); m_glass.albedo_color = Color(0.08, 0.10, 0.13); m_glass.roughness = 0.3
		var lower := _box(Vector3(1.75, 0.62, 4.10), m_body)
		lower.position = Vector3(0.0, 0.56, 0.0)
		n.add_child(lower)
		var cabin := _box(Vector3(1.56, 0.58, 2.05), m_glass)
		cabin.position = Vector3(0.0, 1.12, 0.15)
		n.add_child(cabin)
		for wz in [-1.28, 1.28]:
			for side in [-0.88, 0.88]:
				var wh := _box(Vector3(0.24, 0.56, 0.56), m_dark)
				wh.position = Vector3(side, 0.28, wz)
				n.add_child(wh)

	if burning and effects != null:
		var hood_pt := pos + Vector3(-sin(yaw) * -1.0, 0.85, -cos(yaw) * -1.0)
		effects.add_ambient_fire(hood_pt, 1.1)

	if physics != null:
		physics.register_wreck_circle(pos.x, pos.z, 2.0, n, burning)

	return n

static func _box(sz: Vector3, mat: Material) -> MeshInstance3D:
	var bm := BoxMesh.new(); bm.size = sz
	var mi := MeshInstance3D.new(); mi.mesh = bm; mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return mi
