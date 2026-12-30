extends SceneTree
# Military base generator preview over the real Main scene world.
# Run: xvfb-run Godot --path . --script tests/MilitaryBasePreview.gd

var _cam: Camera3D
var _frame := 0
var _shot := 0
const OUT := "/home/hatch/workspace/projects/"

func _initialize() -> void:
	var scene: PackedScene = load("res://scenes/Main.tscn")
	root.add_child(scene.instantiate())
	_cam = Camera3D.new()
	_cam.fov = 42.0
	_cam.far = 1800.0
	root.add_child(_cam)
	root.size = Vector2i(1600, 1000)

func _process(_delta: float) -> bool:
	_frame += 1
	if _frame < 30:
		return false
	_frame = 0
	_cam.current = true
	for n in root.find_children("*", "CanvasLayer", true, false):
		(n as CanvasLayer).visible = false
	match _shot:
		0: # first frame: spawn at parade edge looking east to gate/city
			_cam.position = Vector3(-1432, 30, 34)
			_cam.look_at(Vector3(-1388, 0, -6))
		1:
			_save("Last-base-spawn.png")
			_cam.position = Vector3(-1495, 95, 95)
			_cam.look_at(Vector3(-1408, 0, -20))
		2:
			_save("Last-base-panorama.png")
			_cam.position = Vector3(-1348, 22, 30)
			_cam.look_at(Vector3(-1378, 2, -6))
		3:
			_save("Last-base-checkpoint.png")
			_cam.position = Vector3(-1388, 34, 22)
			_cam.look_at(Vector3(-1424, 0, -18))
		4:
			_save("Last-base-parade.png")
			_cam.position = Vector3(-1382, 26, 58)
			_cam.look_at(Vector3(-1416, 0, 28))
		5:
			_save("Last-base-tents.png")
			_cam.position = Vector3(-1368, 34, -8)
			_cam.look_at(Vector3(-1406, 0, -48))
		6:
			_save("Last-base-repair.png")
			_cam.position = Vector3(-1388, 30, 74)
			_cam.look_at(Vector3(-1417, 1, 34))
		7:
			_save("Last-base-breach.png")
			var sun: DirectionalLight3D = null
			for n in root.find_children("*", "DirectionalLight3D", true, false):
				if (n as DirectionalLight3D).shadow_enabled:
					sun = n
			for n in root.find_children("*", "WorldEnvironment", true, false):
				AtmosphereBuilder.apply_light_preset("dusk",
					(n as WorldEnvironment).environment, sun)
				var e2 := (n as WorldEnvironment).environment
				e2.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
				e2.ambient_light_color = Color(0.30, 0.34, 0.46)
				e2.ambient_light_energy = 0.5
			AtmosphereBuilder.set_wetness(1.0)
			_cam.position = Vector3(-1352, 30, 52)
			_cam.look_at(Vector3(-1412, 2, -18))
		8:
			_save("Last-base-evening.png")
			print("[BASE-PREVIEW] done")
			return true
	_shot += 1
	return false

func _save(name: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png(OUT + name)
	print("[BASE-PREVIEW] saved ", name, " ", img.get_size())
