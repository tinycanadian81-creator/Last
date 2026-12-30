extends SceneTree
# Ural landscape preview: panorama with foothills/forest, TV tower
# on its sopka, private sector + garages + LEP close, evening.
# Run: xvfb-run Godot --path . --script tests/UralLandscapePreview.gd

var _cam: Camera3D
var _sun: DirectionalLight3D
var _env: Environment
var _frame := 0
var _shot := 0
const OUT := "/home/hatch/workspace/projects/"

func _initialize() -> void:
	var root3d := Node3D.new()
	root.add_child(root3d)
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color(0.55, 0.68, 0.82)
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color(0.75, 0.80, 0.88)
	_env.ambient_light_energy = 0.55
	_env.fog_enabled = true
	_env.fog_light_color = Color(0.46, 0.52, 0.58)
	_env.fog_density = 0.0006
	_env.fog_depth_begin = 260.0
	_env.fog_depth_end = 900.0
	var we := WorldEnvironment.new()
	we.environment = _env
	root3d.add_child(we)
	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = Vector3(-48.0, -32.0, 0.0)
	_sun.light_energy = 1.15
	_sun.shadow_enabled = true
	root3d.add_child(_sun)
	# City ground + a few panel blocks for scale against the belt.
	_box(root3d, Vector3(0, -0.16, 0), Vector3(700, 0.2, 420), Color(0.40, 0.47, 0.33))
	_box(root3d, Vector3(0, -0.11, 0), Vector3(700, 0.2, 18), Color(0.30, 0.31, 0.33))
	PanelkiGenerator.reset()
	var specs := [[3, 9, 30.0], [9, 5, 18.0], [15, 9, 26.0], [7, 12, 20.0]]
	var x := -80.0
	for spec in specs:
		var bw: float = spec[2]
		var bh := float(spec[1]) * PanelkiGenerator.FLOOR_H
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = ProceduralTextures.get_texture(
			PanelkiGenerator.facade_variant(spec[0]))
		mat.albedo_color = Color(0.76, 0.73, 0.68)
		mat.roughness = 0.88
		mat.uv1_scale = Vector3(bw / 13.6, bh / 10.8, 1.0)
		_box(root3d, Vector3(x + bw * 0.5, bh * 0.5, -34), Vector3(bw, bh, 12),
			Color.WHITE, mat)
		PanelkiGenerator.decorate(Vector2(x + bw * 0.5, -34), bw, 12.0,
			spec[1], 0.0, spec[0], 1.0, true)
		x += bw + 9.0
	PanelkiGenerator.finish(root3d)
	UralLandscapeBuilder.build(root3d)
	print("[URAL] stats=", UralLandscapeBuilder.stats)
	_cam = Camera3D.new()
	_cam.fov = 42.0
	_cam.far = 1400.0
	root3d.add_child(_cam)
	root.size = Vector2i(1600, 1000)

func _box(parent: Node3D, pos: Vector3, size: Vector3, col: Color,
		mat: Material = null) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	if mat != null:
		mi.material_override = mat
	else:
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
		0: # panorama: city, forest belt, sopki, tower on horizon
			_cam.position = Vector3(-190, 85, 215)
			_cam.look_at(Vector3(30, 18, -160))
		1:
			_save("Last-ural-panorama.png")
			_cam.position = Vector3(-70, 95, -150)
			_cam.look_at(Vector3(60, 62, -330))
		2:
			_save("Last-ural-tower.png")
			_cam.position = Vector3(-640, 26, 285)
			_cam.look_at(Vector3(-560, 2, 352))
		3:
			_save("Last-ural-private.png")
			_env.background_color = Color(0.10, 0.13, 0.24)
			_env.ambient_light_color = Color(0.34, 0.40, 0.58)
			_env.ambient_light_energy = 0.34
			_sun.light_energy = 0.18
			_sun.light_color = Color(0.95, 0.62, 0.42)
			_cam.position = Vector3(-150, 55, 150)
			_cam.look_at(Vector3(40, 22, -180))
		4:
			_save("Last-ural-evening.png")
			print("[URAL] done")
			return true
	_shot += 1
	return false

func _save(name: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png(OUT + name)
	print("[URAL] saved ", name, " ", img.get_size())
