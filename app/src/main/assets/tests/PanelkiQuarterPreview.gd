extends SceneTree
# Test quarter preview: 7 seed-varied panel blocks along a street,
# rendered day / night / facade close / entrance close.
# Run: xvfb-run Godot --path . --script tests/PanelkiQuarterPreview.gd
# (not part of smoke tests; writes PNGs next to the repo projects dir)

var _cam: Camera3D
var _sun: DirectionalLight3D
var _env: Environment
var _frame := 0
var _shot := 0

const OUT := "/home/hatch/workspace/projects/"
const SPECS := [
	# seed, floors, width, depth  (shops on seeds 3/9/15 by roll)
	[5, 5, 24.0, 11.0], [3, 9, 30.0, 12.0], [7, 12, 20.0, 13.0],
	[9, 5, 18.0, 11.0], [11, 16, 22.0, 14.0], [15, 9, 26.0, 12.0],
	[33, 14, 20.0, 13.0],
]

func _initialize() -> void:
	var root3d := Node3D.new()
	root.add_child(root3d)
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color(0.55, 0.68, 0.82)
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color(0.75, 0.80, 0.88)
	_env.ambient_light_energy = 0.55
	var we := WorldEnvironment.new()
	we.environment = _env
	root3d.add_child(we)
	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = Vector3(-48.0, -32.0, 0.0)
	_sun.light_energy = 1.15
	_sun.shadow_enabled = true
	root3d.add_child(_sun)
	# Ground, street, courtyard grass.
	_box(root3d, Vector3(0, -0.16, 0), Vector3(300, 0.2, 160), Color(0.40, 0.47, 0.33))
	_box(root3d, Vector3(0, -0.11, 26), Vector3(260, 0.2, 22), Color(0.30, 0.31, 0.33))
	_box(root3d, Vector3(0, -0.13, -30), Vector3(260, 0.2, 44), Color(0.34, 0.44, 0.28))
	_box(root3d, Vector3(0, -0.12, 8), Vector3(260, 0.2, 14), Color(0.42, 0.48, 0.34))
	PanelkiGenerator.reset()
	var x := -96.0
	for spec in SPECS:
		var seed_v: int = spec[0]
		var floors: int = spec[1]
		var bw: float = spec[2]
		var bd: float = spec[3]
		var bh := float(floors) * PanelkiGenerator.FLOOR_H
		var centre := Vector2(x + bw * 0.5, 0.0)
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = ProceduralTextures.get_texture(
			PanelkiGenerator.facade_variant(seed_v))
		mat.albedo_color = Color(0.76, 0.73, 0.68)
		mat.roughness = 0.88
		mat.uv1_scale = Vector3(bw / 13.6, bh / 10.8, 1.0)
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		_box(root3d, Vector3(centre.x, bh * 0.5, 0), Vector3(bw, bh, bd), Color.WHITE, mat)
		_box(root3d, Vector3(centre.x, bh + 0.06, 0), Vector3(bw + 0.3, 0.12, bd + 0.3),
			Color(0.36, 0.36, 0.38))
		PanelkiGenerator.decorate(centre, bw, bd, floors, 0.0, seed_v, 1.0, true)
		x += bw + 7.0
	var dc := PanelkiGenerator.finish(root3d)
	print("[QUARTER] stats=", PanelkiGenerator.stats, " draw_calls=", dc)
	_cam = Camera3D.new()
	_cam.fov = 42.0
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
		0: # quarter, day, isometric-ish from street
			_cam.position = Vector3(-72, 36, 92)
			_cam.look_at(Vector3(2, 9, 0))
		1:
			_save("Last-panelki-quarter-day.png")
			_env.background_color = Color(0.05, 0.08, 0.16)
			_env.ambient_light_color = Color(0.30, 0.38, 0.55)
			_env.ambient_light_energy = 0.32
			_sun.light_energy = 0.16
			_sun.light_color = Color(0.65, 0.75, 0.95)
			_cam.position = Vector3(46, 26, 78)
			_cam.look_at(Vector3(-4, 10, 0))
		2:
			_save("Last-panelki-quarter-night.png")
			_env.background_color = Color(0.55, 0.68, 0.82)
			_env.ambient_light_color = Color(0.75, 0.80, 0.88)
			_env.ambient_light_energy = 0.55
			_sun.light_energy = 1.15
			_sun.light_color = Color.WHITE
			_cam.position = Vector3(-46, 10, 34)
			_cam.look_at(Vector3(-52, 8, 0))
		3:
			_save("Last-panelki-facade-close.png")
			_cam.position = Vector3(-76, 3.4, -23)
			_cam.look_at(Vector3(-84, 1.9, -5.5))
		4:
			_save("Last-panelki-entrance-close.png")
			print("[QUARTER] done")
			return true
	_shot += 1
	return false

func _save(name: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png(OUT + name)
	print("[QUARTER] saved ", name, " ", img.get_size())
