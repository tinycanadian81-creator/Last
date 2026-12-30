extends SceneTree
# Visual-fix previews. Run: xvfb-run Godot --path . --script tests/FixPreview.gd
# Optional user arg: shot name filter, e.g. -- soldiers

var _cam: Camera3D
var _inst: Node
var _frame := 0
var _shot := 0
var _shots: Array = []
const OUT := "/home/hatch/workspace/projects/"

func _initialize() -> void:
	var scene: PackedScene = load("res://scenes/Main.tscn")
	var inst: Node = scene.instantiate()
	_inst = inst
	root.add_child(inst)
	_stage_soldiers_t72(inst)
	_cam = Camera3D.new()
	_cam.fov = 40.0
	_cam.far = 1800.0
	root.add_child(_cam)
	root.size = Vector2i(1600, 1000)
	_shots = [
		["Last-fix-soldiers-t72.png", Vector3(-1402.0, 2.2, 13.0), Vector3(-1402.0, 1.0, 0.0)],
		["Last-fix-checkpoint.png", Vector3(-1352.0, 7.0, 26.0), Vector3(-1376.0, 1.5, -2.0)],
		["Last-fix-village.png", Vector3(-428.0, 9.0, 44.0), Vector3(-440.0, 1.5, 20.0)],
		["Last-fix-destruction.png", Vector3(-427.0, 5.5, -1.0), Vector3(-446.0, 1.0, -21.0)],
		["Last-fix-quarter.png", Vector3(-60.0, 26.0, 62.0), Vector3(-30.0, 6.0, 22.0)],
		["Last-fix-fields.png", Vector3(-895.0, 9.0, 44.0), Vector3(-985.0, 0.0, 6.0)],
		["Last-fix2-exit.png", Vector3(-1348.0, 9.0, 30.0), Vector3(-1376.0, 1.5, -2.0)],
		["Last-fix2-oldtown.png", Vector3(-600.0, 34.0, 210.0), Vector3(-575.0, 0.0, 130.0)],
		["Last-fix2-river.png", Vector3(-520.0, 16.0, 235.0), Vector3(-560.0, 0.0, 185.0)],
		["Last-fix2-evening.png", Vector3(-615.0, 22.0, 95.0), Vector3(-585.0, 1.0, 55.0)],
	]
	var want := OS.get_cmdline_user_args()
	if not want.is_empty():
		_shots = _shots.filter(func(s: Array) -> bool:
			return want.has(String(s[0]).trim_prefix("Last-fix-").trim_suffix(".png")))

func _process(_delta: float) -> bool:
	for sv in _stage_soldiers:
		(sv as SoldierVisual).animate(0.016, 0.0, "shoot")
	_frame += 1
	if _frame < 40:
		return false
	_frame = 0
	_cam.current = true
	for n in root.find_children("*", "CanvasLayer", true, false):
		(n as CanvasLayer).visible = false
	if _shot > 0:
		_save(String(_shots[_shot - 1][0]))
	if _shot >= _shots.size():
		print("[FIX-PREVIEW] done")
		return true
	var spec: Array = _shots[_shot]
	if String(spec[0]) == "Last-fix-destruction.png" and _inst != null:
		# Shell the village house in frame: voxel carve + rubble pile.
		var hit := Vector3(-446.0, 1.7, -21.0)
		if _inst.get("_voxels") != null:
			_inst._voxels.carve_crater(hit, 4.2, _inst._effects, 6.5)
		_inst._spawn_rubble(hit)
		_inst._spawn_ground_crater(hit)
		_inst._effects.spawn_explosion(hit + Vector3(0, 1.0, 0), 3.5)
		_inst._effects.tick(0.05, 1.0, _cam.position)
	_cam.position = spec[1]
	_cam.look_at(spec[2])
	_shot += 1
	return false

var _stage_soldiers: Array = []

func _stage_soldiers_t72(inst: Node) -> void:
	# T-72 + a row of soldiers at the unified scale on the parade edge,
	# plus 1.5 m / 1.73 m ruler bars so height reads off the screenshot.
	var refs := T72Builder.build()
	var tank := refs["root"] as Node3D
	tank.position = Vector3(-1400.0, 0.0, -2.0)
	tank.rotation.y = -PI * 0.5
	inst.add_child(tank)
	for i in 4:
		var sv := SoldierVisual.new()
		sv.scale = Vector3.ONE * SoldierVisual.SCALE
		sv.position = Vector3(-1404.5 + float(i) * 1.6, 0.0, 3.2)
		sv.rotation.y = PI
		sv.set_pose("guard", true)
		sv.set_rifle_mode("aim")
		inst.add_child(sv)
		_stage_soldiers.append(sv)
	for spec in [[1.5, Color(0.2, 0.6, 1.0)], [1.73, Color(1.0, 0.3, 0.2)]]:
		var bar := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(7.0, 0.03, 0.03)
		bar.mesh = bm
		var m := StandardMaterial3D.new()
		m.albedo_color = spec[1]
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bar.material_override = m
		bar.position = Vector3(-1402.0, float(spec[0]), 3.2)
		inst.add_child(bar)

func _save(name: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png(OUT + name)
	print("[FIX-PREVIEW] saved ", name, " ", img.get_size())
