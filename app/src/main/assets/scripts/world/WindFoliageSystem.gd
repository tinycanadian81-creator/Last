extends Node3D
class_name WindFoliageSystem

var _grass_mmi: MultiMeshInstance3D = null
var _grass_mat: ShaderMaterial = null
var _trees: Array[Dictionary] = []

# Shared meshes/materials across all trees to minimize draw-state switches and memory.
var _shared_ready: bool = false
var _m_trunk_birch: StandardMaterial3D
var _m_trunk_pine: StandardMaterial3D
var _m_birch_mark: StandardMaterial3D
var _m_leaves: Array[StandardMaterial3D] = []
var _mesh_trunk_birch: CylinderMesh
var _mesh_trunk_pine: CylinderMesh
var _mesh_mark: BoxMesh
var _mesh_pine_cones: Array[CylinderMesh] = []
var _mesh_birch_lobes: Array[SphereMesh] = []
var _wind_strength: float = 0.22

func _ready() -> void:
	_init_shared_tree_assets()
	_init_grass()

func _init_shared_tree_assets() -> void:
	if _shared_ready:
		return
	_shared_ready = true

	_m_trunk_birch = StandardMaterial3D.new()
	_m_trunk_birch.albedo_color = Color(0.86, 0.85, 0.81)
	_m_trunk_birch.roughness = 0.86

	_m_trunk_pine = StandardMaterial3D.new()
	_m_trunk_pine.albedo_color = Color(0.28, 0.19, 0.12)
	_m_trunk_pine.roughness = 0.90

	_m_birch_mark = StandardMaterial3D.new()
	_m_birch_mark.albedo_color = Color(0.16, 0.16, 0.16)

	var leaf_cols: Array[Color] = [
		Color(0.27, 0.44, 0.20),
		Color(0.13, 0.28, 0.15),
		Color(0.23, 0.39, 0.18),
	]
	for lc in leaf_cols:
		var ml := StandardMaterial3D.new()
		ml.albedo_color = lc
		ml.roughness = 0.88
		_m_leaves.append(ml)

	_mesh_trunk_birch = CylinderMesh.new()
	_mesh_trunk_birch.top_radius = 0.14
	_mesh_trunk_birch.bottom_radius = 0.25
	_mesh_trunk_birch.height = 3.1
	_mesh_trunk_birch.radial_segments = 6

	_mesh_trunk_pine = CylinderMesh.new()
	_mesh_trunk_pine.top_radius = 0.14
	_mesh_trunk_pine.bottom_radius = 0.25
	_mesh_trunk_pine.height = 3.6
	_mesh_trunk_pine.radial_segments = 6

	_mesh_mark = BoxMesh.new()
	_mesh_mark.size = Vector3(0.38, 0.14, 0.38)

	for ci in 3:
		var cone := CylinderMesh.new()
		cone.top_radius = 0.08
		cone.bottom_radius = 2.05 - float(ci) * 0.45
		cone.height = 2.5 - float(ci) * 0.25
		cone.radial_segments = 7
		_mesh_pine_cones.append(cone)

	var lobe_specs := [
		[1.65, 2.3],
		[1.25, 1.85],
		[1.30, 1.9],
		[1.15, 1.7],
	]
	for sp in lobe_specs:
		var sph := SphereMesh.new()
		sph.radius = float(sp[0])
		sph.height = float(sp[1])
		sph.radial_segments = 7
		sph.rings = 4
		_mesh_birch_lobes.append(sph)

func _init_grass() -> void:
	var bm := BoxMesh.new()
	bm.size = Vector3(0.18, 0.65, 0.08)

	var shader := load("res://shaders/grass_wind.gdshader") as Shader
	var mat: Material
	if shader != null:
		_grass_mat = ShaderMaterial.new()
		_grass_mat.shader = shader
		_grass_mat.set_shader_parameter("wind_strength", _wind_strength)
		_grass_mat.set_shader_parameter("wind_speed", 2.1)
		_grass_mat.set_shader_parameter("wind_dir", Vector2(0.92, 0.39))
		mat = _grass_mat
	else:
		var sm := StandardMaterial3D.new()
		sm.vertex_color_use_as_albedo = true
		sm.roughness = 0.88
		mat = sm

	var count := 900
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = bm
	mm.instance_count = count

	var grass_palette := [
		Color(0.22, 0.36, 0.16),
		Color(0.27, 0.41, 0.19),
		Color(0.30, 0.38, 0.18),
		Color(0.18, 0.31, 0.14),
	]
	# Clustered bunches with jitter instead of uniform singles.
	var rng := RandomNumberGenerator.new()
	rng.seed = 5150
	var placed := 0
	while placed < count:
		var cx := rng.randf_range(-1452.0, 142.0)
		var cz := rng.randf_range(-52.0, 52.0)
		if absf(cz) < 10.0:
			cz += 13.0 if (placed % 2 == 0) else -13.0
		if cx > -1450.0 and cx < -1362.0 and cz > -72.0 and cz < 27.0:
			cz = 33.0 if (placed % 2 == 0) else -76.0
		var radius := rng.randf_range(0.9, 2.8)
		var col: Color = grass_palette[rng.randi() % grass_palette.size()]
		for k in 6:
			if placed >= count:
				break
			var gx := cx + (rng.randf() + rng.randf() - 1.0) * radius
			var gz := cz + (rng.randf() + rng.randf() - 1.0) * radius
			var yaw := rng.randf() * TAU
			var sy := rng.randf_range(0.75, 1.30)
			var sxz := rng.randf_range(0.8, 1.5)
			var b := Basis(Vector3.UP, yaw).scaled(Vector3(sxz, sy, sxz))
			mm.set_instance_transform(placed, Transform3D(b, Vector3(gx, 0.30 * sy, gz)))
			mm.set_instance_color(placed, col.lerp(
				grass_palette[rng.randi() % grass_palette.size()], 0.35))
			placed += 1

	_grass_mmi = MultiMeshInstance3D.new()
	_grass_mmi.multimesh = mm
	_grass_mmi.material_override = mat
	_grass_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_grass_mmi.visibility_range_end = 125.0
	_grass_mmi.visibility_range_end_margin = 20.0
	_grass_mmi.custom_aabb = AABB(Vector3(-1460.0, -1.0, -90.0),
		Vector3(1620.0, 4.0, 180.0))
	add_child(_grass_mmi)

func set_wind_strength(val: float) -> void:
	_wind_strength = clampf(val, 0.0, 1.0)
	if _grass_mat != null:
		_grass_mat.set_shader_parameter("wind_strength", _wind_strength)

func add_tree(pos: Vector3, species: int = 0) -> void:
	if not _shared_ready:
		_init_shared_tree_assets()

	var tree_node := Node3D.new()
	tree_node.position = pos
	tree_node.rotation.y = randf() * TAU
	var sc := randf_range(0.88, 1.24)
	tree_node.scale = Vector3(sc, sc, sc)
	add_child(tree_node)

	var trunk_h := 3.6 if species == 1 else 3.1
	var tmi := MeshInstance3D.new()
	tmi.mesh = _mesh_trunk_pine if species == 1 else _mesh_trunk_birch
	tmi.material_override = _m_trunk_pine if species == 1 else _m_trunk_birch
	tmi.position = Vector3(0.0, trunk_h * 0.5, 0.0)
	tmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	tmi.visibility_range_end = 155.0
	tree_node.add_child(tmi)

	if species == 0:
		for bi in 3:
			var bmi := MeshInstance3D.new()
			bmi.mesh = _mesh_mark
			bmi.material_override = _m_birch_mark
			bmi.position = Vector3(0.0, 0.65 + float(bi) * 0.72, 0.0)
			bmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			bmi.visibility_range_end = 90.0
			tree_node.add_child(bmi)

	var crown := Node3D.new()
	crown.position = Vector3(0.0, trunk_h - 0.3, 0.0)
	tree_node.add_child(crown)

	var m_leaf: StandardMaterial3D = _m_leaves[species % 3]
	if species == 1:
		for ci in 3:
			var cmi := MeshInstance3D.new()
			cmi.mesh = _mesh_pine_cones[ci]
			cmi.material_override = m_leaf
			cmi.position = Vector3(0.0, 0.4 + float(ci) * 1.45, 0.0)
			cmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if ci == 0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			cmi.visibility_range_end = 155.0
			crown.add_child(cmi)
	else:
		var lobe_offsets := [
			Vector3(0.0, 1.35, 0.0),
			Vector3(0.85, 0.85, 0.45),
			Vector3(-0.75, 0.95, -0.55),
			Vector3(0.15, 1.85, -0.35),
		]
		for li in _mesh_birch_lobes.size():
			var smi := MeshInstance3D.new()
			smi.mesh = _mesh_birch_lobes[li]
			smi.material_override = m_leaf
			smi.position = lobe_offsets[li]
			smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if li == 0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			smi.visibility_range_end = 155.0
			crown.add_child(smi)

	_trees.append({"node": tree_node, "crown": crown, "pos": pos, "alive": true, "phase": randf() * TAU})

var _tick_n := 0
func tick(time_sec: float) -> void:
	# Perf: tree crowns sway on alternate frames.
	_tick_n += 1
	if _tick_n % 2 != 0:
		return
	for tr in _trees:
		if not tr["alive"]:
			continue
		var cr: Node3D = tr["crown"]
		var ph: float = tr["phase"]
		cr.rotation.z = sin(time_sec * 1.7 + ph) * (0.18 * _wind_strength)
		cr.rotation.x = cos(time_sec * 1.3 + ph) * (0.10 * _wind_strength)

func crush_trees_near(pos: Vector3, radius: float, effects: Node) -> void:
	var r2 := radius * radius
	for tr in _trees:
		if not tr["alive"]:
			continue
		var tp: Vector3 = tr["pos"]
		var dx := tp.x - pos.x
		var dz := tp.z - pos.z
		if dx * dx + dz * dz < r2:
			tr["alive"] = false
			var node: Node3D = tr["node"]
			var dir := Vector3(dx, 0.0, dz)
			if dir.length_squared() < 0.0001:
				dir = Vector3.RIGHT
			dir = dir.normalized()
			node.rotation.z = -dir.x * 1.38
			node.rotation.x = dir.z * 1.38
			if effects != null:
				effects.spawn_debris(tp + Vector3(0.0, 1.5, 0.0), Color(0.24, 0.36, 0.18), 6)
