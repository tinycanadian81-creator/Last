extends RefCounted
class_name VehicleWreckSystem

# Abandoned civilian cars for the zombie apocalypse: modern Ladas, Toyotas and
# Chinese brands (Haval, Chery, Geely), drawn procedurally and merged into a
# single vertex-coloured mesh per car (1 draw call). Some burn, some are
# blood-smeared with open doors and flat tyres.

const MODELS := [
	{"brand": "ВАЗ-2101", "file": "vaz2101", "len": 3.96},
	{"brand": "Лада седан", "file": "lada_sedan", "len": 5.10},
	{"brand": "ВАЗ-21099", "file": "vaz21099", "len": 4.70},
	{"brand": "Нива", "file": "niva", "len": 3.96},
	{"brand": "Внедорожник", "file": "suv", "len": 4.99},
	{"brand": "Универсал", "file": "wagon", "len": 4.21},
	{"brand": "Седан", "file": "sedan2", "len": 4.00},
	{"brand": "Волга", "file": "volga", "len": 5.02},
	{"brand": "Москвич", "file": "moskvich", "len": 4.54},
	{"brand": "Хэтчбек", "file": "hatch", "len": 4.92},
	{"brand": "Седан-3", "file": "sedan3", "len": 4.16},
	{"brand": "КамАЗ пожарный", "file": "kamaz_fire", "len": 8.54},
]
static var _scenes: Dictionary = {}
static func _car_scene(file: String) -> PackedScene:
	if not _scenes.has(file):
		_scenes[file] = load("res://models/cars/%s.glb" % file)
	return _scenes[file]

static var _mat: StandardMaterial3D = null
static var brand_counts: Dictionary = {}

static func spawn_all(parent: Node3D, physics: Node, effects: Node) -> Array[Node3D]:
	var group := Node3D.new()
	group.name = "VehicleWrecks"
	parent.add_child(group)
	brand_counts.clear()
	var out: Array[Node3D] = []
	var paints := [
		Color(0.88, 0.88, 0.90), Color(0.62, 0.64, 0.68), Color(0.12, 0.13, 0.16),
		Color(0.55, 0.10, 0.12), Color(0.14, 0.28, 0.55), Color(0.75, 0.72, 0.68),
		Color(0.20, 0.38, 0.30), Color(0.85, 0.55, 0.16), Color(0.45, 0.52, 0.60),
	]
	# [x, z, yaw, burning, bloody]
	var hw_pts := [
		[-442, -3.2, 0.4, true, false], [-418, 3.4, -0.5, false, true], [-392, -3.0, 2.7, true, false],
		[-452, 4.6, 0.15, false, true], [-404, -5.2, 3.0, true, false], [-368, 5.0, -0.3, false, true],
		[-416, -18.0, 1.45, false, true], [-403, -21.0, 1.62, true, false], [-410, -27.5, 0.2, false, true],
		[-372, 3.2, 0.2, false, true], [-194, 3.2, 0.7, true, false], [-182, -3.5, -2.5, false, true],
		[-169, 3.1, 1.1, true, false], [-156, -2.8, 0.3, false, false], [-146, 3.5, -0.8, false, true],
	]
	for i in hw_pts.size():
		var p: Array = hw_pts[i]
		out.append(_spawn_car(group, physics, effects, Vector3(p[0], 0.0, p[1]), p[2],
			paints[i % paints.size()], p[3], p[4], i % MODELS.size(), i % 5 == 0))
	# Mashgorodok: prospekt, Medeo parking, courtyards
	var mash_pts := [
		[-348, -3.4, 0.2, false, true], [-336, 3.6, 2.9, true, false], [-318, -3.2, -0.4, false, true],
		[-300, 3.4, 0.9, false, false], [-288, -15.8, 1.57, false, true], [-282, -16.2, 1.62, true, false],
		[-262, -15.8, 1.52, false, true], [-256, -16.4, 1.70, false, false], [-240, 3.5, -2.8, true, false],
		[-228, -3.4, 0.5, false, true], [-216, 3.3, 1.2, false, false], [-306, 14.5, 0.1, false, true],
		[-272, 14.8, 3.0, true, false], [-234, -14.6, 0.3, false, true],
	]
	for i in mash_pts.size():
		var p: Array = mash_pts[i]
		out.append(_spawn_car(group, physics, effects, Vector3(p[0], 0.0, p[1]), p[2],
			paints[(i + 3) % paints.size()], p[3], p[4], (i * 2 + 1) % MODELS.size(), false))
	# Avtozavod district: prospekt Avtozavodtsev and side streets
	var city_pts := [
		[-132, -3.5, 0.3, true, false], [-122, 3.6, -2.6, true, false], [-104, -3.2, 0.9, false, true],
		[-94, 3.4, 2.8, true, false], [-76, -3.6, -0.4, true, false], [-64, 18.0, 1.4, true, false],
		[-58, -18.0, 1.7, false, true], [-44, 3.4, -0.7, true, false], [-22, -3.6, 2.4, true, false],
		[-12, 3.8, 0.5, false, true], [10, -3.5, -1.1, true, false], [24, 3.4, 2.9, true, false],
		[42, -3.6, 0.2, true, false], [56, 18.0, 1.5, false, true], [64, -22.0, -1.6, true, false],
		[72, -3.6, 0.7, true, false], [104, 3.4, 2.3, false, true], [110, 18.0, 1.3, true, false],
		[116, -24.0, -1.4, false, true], [128, -3.4, -0.5, true, false],
		[-42, -34.0, 1.6, false, true], [25, -34.0, -1.5, true, false],
		[-42, 38.0, 1.4, false, true], [25, 38.0, -1.7, false, true],
	]
	for i in city_pts.size():
		var p: Array = city_pts[i]
		out.append(_spawn_car(group, physics, effects, Vector3(p[0], 0.0, p[1]), p[2],
			paints[(i + 1) % paints.size()], p[3], p[4], (i * 3 + 2) % MODELS.size(), i % 7 == 0))
	return out

static func _spawn_car(parent: Node3D, physics: Node, effects: Node, pos: Vector3, yaw: float,
		paint: Color, burning: bool, bloody: bool, model_idx: int, police: bool) -> Node3D:
	var model: Dictionary = MODELS[model_idx % MODELS.size()]
	var brand := String(model["brand"])
	brand_counts[brand] = int(brand_counts.get(brand, 0)) + 1
	var n := Node3D.new()
	n.name = "Wreck_" + brand.replace(" ", "_")
	n.position = pos
	n.rotation.y = yaw
	if bloody and not burning:
		n.rotation.z = 0.035 # flat tyre sag
	parent.add_child(n)
	var car_node: Node3D = _car_scene(String(model["file"])).instantiate()
	var tint := paint
	if police:
		tint = Color(0.92, 0.93, 0.96)
	if burning:
		tint = Color(0.22, 0.20, 0.19)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = tint
	mat.roughness = 0.85 if burning else 0.48
	mat.metallic = 0.05 if burning else 0.28
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for mi in car_node.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = mat
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		(mi as MeshInstance3D).visibility_range_end = 260.0
	n.add_child(car_node)
	if bloody and not burning:
		var blood := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.9, 0.03, 1.4)
		blood.mesh = bm
		var bmat := StandardMaterial3D.new()
		bmat.albedo_color = Color(0.42, 0.04, 0.05, 0.85)
		bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		blood.material_override = bmat
		blood.position = Vector3(0.7, 0.04, 0.3)
		n.add_child(blood)
	if burning and effects != null:
		var hood_pt := pos + Vector3(sin(yaw) * 1.1, 0.85, cos(yaw) * 1.1)
		effects.add_ambient_fire(hood_pt, 1.15)
		effects.add_ambient_fire(pos + Vector3(0.0, 1.0, 0.0), 0.85)
	if physics != null:
		physics.register_wreck_circle(pos.x, pos.z, float(model["len"]) * 0.42, n, burning)
	return n

static func _build_car_mesh(model: Dictionary, paint: Color, burning: bool, bloody: bool, police: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var L := float(model["len"]); var W := float(model["wid"]); var H := float(model["h"])
	var body := String(model["body"])
	var col := paint
	if police:
		col = Color(0.90, 0.91, 0.93)
	if burning:
		col = Color(0.16, 0.14, 0.13)
	var glass := Color(0.06, 0.08, 0.11) if not burning else Color(0.03, 0.03, 0.03)
	var dark := Color(0.08, 0.08, 0.09)
	var blood := Color(0.45, 0.05, 0.06)
	# Lower body + hood/trunk shaping by body type (forward = -Z)
	var belt := H * 0.58
	_box(st, Vector3(0, belt * 0.62, 0), Vector3(W, belt * 0.85, L * 0.96), col)
	_box(st, Vector3(0, belt * 0.98, -L * 0.36), Vector3(W * 0.94, H * 0.10, L * 0.30), col.darkened(0.05)) # hood
	if body == "sedan":
		_box(st, Vector3(0, belt * 1.0, L * 0.38), Vector3(W * 0.94, H * 0.11, L * 0.24), col.darkened(0.04)) # trunk
	# Cabin / greenhouse
	var cabin_len := L * (0.62 if body in ["suv", "crossover"] else 0.50)
	var cabin_z := L * (0.06 if body in ["suv", "crossover", "hatch"] else 0.02)
	_box(st, Vector3(0, belt + (H - belt) * 0.42, cabin_z), Vector3(W * 0.88, (H - belt) * 0.85, cabin_len), glass)
	_box(st, Vector3(0, H - 0.05, cabin_z), Vector3(W * 0.84, 0.10, cabin_len * 0.92), col.darkened(0.08)) # roof
	if body in ["suv", "crossover"]:
		_box(st, Vector3(0, H + 0.04, cabin_z), Vector3(W * 0.70, 0.07, cabin_len * 0.7), dark) # roof rails block
	# Grille, headlights, taillights, bumpers, plate
	_box(st, Vector3(0, belt * 0.72, -L * 0.49), Vector3(W * 0.62, H * 0.16, 0.08), dark)
	for sx in [-1.0, 1.0]:
		_box(st, Vector3(sx * W * 0.36, belt * 0.86, -L * 0.49), Vector3(W * 0.24, H * 0.11, 0.08),
			Color(0.95, 0.90, 0.70) if not burning else dark)
		_box(st, Vector3(sx * W * 0.36, belt * 0.88, L * 0.49), Vector3(W * 0.26, H * 0.10, 0.08),
			Color(0.70, 0.08, 0.10) if not burning else dark)
	_box(st, Vector3(0, belt * 0.30, -L * 0.50), Vector3(W * 0.98, H * 0.18, 0.14), col.darkened(0.18))
	_box(st, Vector3(0, belt * 0.30, L * 0.50), Vector3(W * 0.98, H * 0.18, 0.14), col.darkened(0.18))
	_box(st, Vector3(0, belt * 0.52, L * 0.505), Vector3(0.52, 0.13, 0.03), Color(0.92, 0.92, 0.90)) # plate
	# Wheels (flat one sinks on bloody cars)
	for wz in [-L * 0.33, L * 0.33]:
		for sx in [-1.0, 1.0]:
			var wy := 0.34
			if bloody and sx > 0.0 and wz < 0.0:
				wy = 0.24
			_box(st, Vector3(sx * W * 0.50, wy, wz), Vector3(0.24, 0.68, 0.68), dark)
			_box(st, Vector3(sx * W * 0.53, wy, wz), Vector3(0.06, 0.34, 0.34), Color(0.55, 0.56, 0.60))
	# Mirrors + door handles line
	for sx in [-1.0, 1.0]:
		_box(st, Vector3(sx * W * 0.55, belt + 0.18, cabin_z - cabin_len * 0.42), Vector3(0.10, 0.14, 0.22), col.darkened(0.1))
		_box(st, Vector3(sx * W * 0.505, belt * 0.92, cabin_z), Vector3(0.03, 0.05, cabin_len * 0.8), dark)
	if police:
		_box(st, Vector3(0, belt * 0.72, 0), Vector3(W * 1.01, H * 0.20, L * 0.7), Color(0.12, 0.30, 0.75))
		_box(st, Vector3(0, H + 0.10, cabin_z), Vector3(0.95, 0.16, 0.28), Color(0.14, 0.42, 0.96))
	if bloody:
		# Blood smeared over hood, door and windshield; driver door hanging open
		_box(st, Vector3(W * 0.18, belt * 1.04, -L * 0.36), Vector3(W * 0.5, 0.04, L * 0.22), blood)
		_box(st, Vector3(-W * 0.505, belt * 0.66, cabin_z - 0.2), Vector3(0.04, H * 0.34, L * 0.30), blood)
		_box(st, Vector3(W * 0.12, belt + (H - belt) * 0.55, cabin_z - cabin_len * 0.51), Vector3(W * 0.45, (H - belt) * 0.5, 0.04), blood.darkened(0.15))
		_box(st, Vector3(-W * 0.72, belt * 0.62, cabin_z - cabin_len * 0.28), Vector3(0.06, H * 0.52, L * 0.24), col.darkened(0.12))
	if burning:
		_box(st, Vector3(0, belt + (H - belt) * 0.5, cabin_z), Vector3(W * 0.7, (H - belt) * 0.7, cabin_len * 0.8), Color(0.05, 0.04, 0.04))
	st.generate_normals()
	return st.commit()

static func _box(st: SurfaceTool, center: Vector3, sz: Vector3, col: Color) -> void:
	var h := sz * 0.5
	var p := [
		center + Vector3(-h.x, -h.y, -h.z), center + Vector3(h.x, -h.y, -h.z),
		center + Vector3(h.x, h.y, -h.z), center + Vector3(-h.x, h.y, -h.z),
		center + Vector3(-h.x, -h.y, h.z), center + Vector3(h.x, -h.y, h.z),
		center + Vector3(h.x, h.y, h.z), center + Vector3(-h.x, h.y, h.z),
	]
	var quads := [[4, 5, 6, 7], [1, 0, 3, 2], [0, 4, 7, 3], [5, 1, 2, 6], [7, 6, 2, 3], [0, 1, 5, 4]]
	for q in quads:
		st.set_color(col); st.add_vertex(p[q[0]])
		st.set_color(col); st.add_vertex(p[q[1]])
		st.set_color(col); st.add_vertex(p[q[2]])
		st.set_color(col); st.add_vertex(p[q[0]])
		st.set_color(col); st.add_vertex(p[q[2]])
		st.set_color(col); st.add_vertex(p[q[3]])
