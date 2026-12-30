extends SceneTree
# GeoJSON alignment preview: debug overlay on/off over old town
# and GIS east, garage plot close. xvfb-run Godot --path . --script
# tests/GeoAlignPreview.gd

var _cam: Camera3D
var _overlay: MeshInstance3D
var _frame := 0
var _shot := 0
const OUT := "/home/hatch/workspace/projects/"

func _initialize() -> void:
	var root3d := Node3D.new()
	root.add_child(root3d)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.68, 0.82)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.78, 0.82, 0.90)
	env.ambient_light_energy = 0.6
	env.fog_enabled = true
	env.fog_light_color = Color(0.46, 0.52, 0.58)
	env.fog_density = 0.0005
	env.fog_depth_begin = 300.0
	env.fog_depth_end = 1100.0
	var we := WorldEnvironment.new()
	we.environment = env
	root3d.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48.0, -32.0, 0.0)
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	root3d.add_child(sun)
	_box(root3d, Vector3(-465, -0.16, -80), Vector3(2100, 0.2, 980),
		Color(0.40, 0.47, 0.33))
	# Building bodies straight from baked GeoJSON data.
	var xf: Array = []
	for b in MiassOldTownData.BUILDINGS:
		var h := float(b[5]) * 3.0
		xf.append(Transform3D(Basis(Vector3.UP, -deg_to_rad(float(b[4])))
			.scaled(Vector3(float(b[2]), h, float(b[3]))),
			Vector3(float(b[0]), h * 0.5, float(b[1]))))
	for b in MiassGisData.BUILDINGS:
		var h2 := float(b[4]) * 3.0
		xf.append(Transform3D(Basis().scaled(
			Vector3(float(b[2]), h2, float(b[3]))),
			Vector3(float(b[0]), h2 * 0.5, float(b[1]))))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var unit := BoxMesh.new()
	unit.size = Vector3.ONE
	mm.mesh = unit
	mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.72, 0.68, 0.62)
	mat.roughness = 0.9
	mmi.material_override = mat
	mmi.custom_aabb = AABB(Vector3(-900, -2, -700), Vector3(1600, 80, 1200))
	root3d.add_child(mmi)
	UralLandscapeBuilder.build(root3d)
	print("[GEO] stats=", UralLandscapeBuilder.stats)
	_overlay = GeoAlign.build_debug_overlay(root3d)
	_cam = Camera3D.new()
	_cam.fov = 42.0
	_cam.far = 1600.0
	root3d.add_child(_cam)
	root.size = Vector2i(1600, 1000)

func _box(parent: Node3D, pos: Vector3, size: Vector3, col: Color) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.95
	mi.material_override = m
	parent.add_child(mi)

func _process(_delta: float) -> bool:
	_frame += 1
	if _frame < 8:
		return false
	_frame = 0
	match _shot:
		0: # old town, debug overlay ON
			_overlay.visible = true
			_cam.position = Vector3(-570, 190, 330)
			_cam.look_at(Vector3(-570, 0, 110))
		1:
			_save("Last-geoalign-oldtown-debug.png")
			_overlay.visible = false
		2:
			_save("Last-geoalign-oldtown.png")
			_overlay.visible = true
			_cam.position = Vector3(300, 230, 190)
			_cam.look_at(Vector3(300, 0, -90))
		3:
			_save("Last-geoalign-gis-debug.png")
			_overlay.visible = false
			_cam.position = Vector3(258, 75, 335)
			_cam.look_at(Vector3(258, 0, 222))
		4:
			_save("Last-geoalign-garages.png")
			print("[GEO] done")
			return true
	_shot += 1
	return false

func _save(name: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png(OUT + name)
	print("[GEO] saved ", name, " ", img.get_size())
