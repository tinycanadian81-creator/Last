extends SceneTree
# Atmosphere preview over the real Main scene world.
# Run: xvfb-run Godot --path . --script tests/AtmospherePreview.gd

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
		0: # courtyard ground wear + props
			_cam.position = Vector3(-88, 34, 74)
			_cam.look_at(Vector3(-20, 0, 24))
		1:
			_save("Last-atmo-courtyard.png")
			# forest edge north of DK toward the tower sopka
			_cam.position = Vector3(150, 95, -130)
			_cam.look_at(Vector3(40, 6, -320))
		2:
			_save("Last-atmo-edge.png")
			# dusk + wet: preset, puddles full, smoke on horizon
			var sun: DirectionalLight3D = null
			for n in root.find_children("*", "DirectionalLight3D", true, false):
				if (n as DirectionalLight3D).shadow_enabled:
					sun = n
			for n in root.find_children("*", "WorldEnvironment", true, false):
				AtmosphereBuilder.apply_light_preset("dusk",
					(n as WorldEnvironment).environment, sun)
			AtmosphereBuilder.set_wetness(1.0)
			for n in root.find_children("*", "Node", true, false):
				if n is WeatherSystem:
					n.set_process(false)
			for n in root.find_children("*", "WorldEnvironment", true, false):
				var e2 := (n as WorldEnvironment).environment
				e2.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
				e2.ambient_light_color = Color(0.30, 0.34, 0.46)
				e2.ambient_light_energy = 0.5
			_cam.position = Vector3(-64, 22, 52)
			_cam.look_at(Vector3(70, 3, -30))
		3:
			_save("Last-atmo-dusk-wet.png")
			print("[ATMO] done")
			return true
	_shot += 1
	return false

func _save(name: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png(OUT + name)
	print("[ATMO] saved ", name, " ", img.get_size())
