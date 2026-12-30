extends SceneTree
# District detail preview over the real Main scene world.
# Run: xvfb-run Godot --path . --script tests/DistrictDetailPreview.gd

var _cam: Camera3D
var _frame := 0
var _shot := 0
const OUT := "/home/hatch/workspace/projects/"

func _initialize() -> void:
	var scene: PackedScene = load("res://scenes/Main.tscn")
	var inst: Node = scene.instantiate()
	root.add_child(inst)
	_cam = Camera3D.new()
	_cam.fov = 42.0
	_cam.far = 1800.0
	root.add_child(_cam)
	root.size = Vector2i(1600, 1000)
	pass

func _process(_delta: float) -> bool:
	_frame += 1
	if _frame < 30:
		return false
	_frame = 0
	_cam.current = true
	for n in root.find_children("*", "CanvasLayer", true, false):
		(n as CanvasLayer).visible = false
	match _shot:
		0:
			_cam.position = Vector3(-46, 20, 44)
			_cam.look_at(Vector3(46, 1, -8))
		1:
			_save("Last-detail-avtozavod.png")
			_cam.position = Vector3(-570, 58, 245)
			_cam.look_at(Vector3(-570, 0, 130))
		2:
			_save("Last-detail-oldtown.png")
			_cam.position = Vector3(-410, 26, 22)
			_cam.look_at(Vector3(-412, 2, -34))
		3:
			_save("Last-detail-gas.png")
			_cam.position = Vector3(206, 7, 230.5)
			_cam.look_at(Vector3(300, 1, 230.5))
		4:
			_save("Last-detail-garages.png")
			# Evening: dim every directional light, keep emission.
			for n in root.find_children("*", "DirectionalLight3D", true, false):
				(n as DirectionalLight3D).light_energy *= 0.18
			for n in root.find_children("*", "WorldEnvironment", true, false):
				var e := (n as WorldEnvironment).environment
				e.ambient_light_energy = 0.16
				e.tonemap_exposure = 0.62
				e.fog_light_color = Color(0.20, 0.24, 0.34)
			_cam.position = Vector3(-30, 48, 66)
			_cam.look_at(Vector3(40, 2, -14))
		5:
			_save("Last-detail-evening.png")
			_cam.position = Vector3(-190, 150, 300)
			_cam.look_at(Vector3(-60, 0, -60))
		6:
			_save("Last-detail-panorama.png")
			print("[DETAIL] done")
			return true
	_shot += 1
	return false

func _save(name: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png(OUT + name)
	print("[DETAIL] saved ", name, " ", img.get_size())
