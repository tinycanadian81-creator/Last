extends Node3D
class_name AssetQAController

# Standalone side-by-side visual QA viewer for comparing Original vs Optimized vs LOD0-3 models
# without modifying Main.tscn or overwriting game assets in app/src/main/assets/.
#
# Controls:
#   Tab / P      : Next / Previous model
#   L            : Cycle LOD level (LOD0 -> LOD1 -> LOD2 -> LOD3)
#   Space        : Toggle Side-by-Side / Overlap mode
#   C            : Cycle Cull Mode Override (Model Default / Force CULL_BACK / Force CULL_DISABLED)
#   A            : Toggle animation playback (if AnimationPlayer exists)
#   WASD + Q/E   : Move camera | Right-Mouse drag: look | Wheel: zoom | R: reset camera

const MODELS := [
	{"id": "btr80a", "orig": "Assets_Original/local_models/btr80a.glb", "opt": "Assets_Optimized/btr80a.glb", "target_size": 7.0, "info": "BTR-80A | 159k->68k tris | 13.8->2.4 MiB | DS 7->0"},
	{"id": "gaz_tigr_free", "orig": "Assets_Original/drive/Техника__gaz_tigr_free.glb", "opt": "Assets_Optimized/gaz_tigr_free.glb", "target_size": 6.2, "info": "GAZ Tigr | 89k->34k tris | 6.3->2.1 MiB | 2 anims"},
	{"id": "vehicle_63bf527a", "orig": "Assets_Original/drive/Техника__63bf527a2a834d99b0a1f29994be2f9d.glb", "opt": "Assets_Optimized/vehicle_63bf527a.glb", "target_size": 7.5, "info": "Vehicle 63bf | 61k->46k tris | 96->16 meshes | DS 16->2"},
	{"id": "sedan1", "orig": "Assets_Original/drive/abandoned_generic_sedan_1_-_game_ready.glb", "opt": "Assets_Optimized/sedan1.glb", "target_size": 4.6, "info": "Sedan 1 | 9.6k->6.5k tris | 16->1 mesh | VRAM 16->4 MiB"},
	{"id": "sedan2", "orig": "Assets_Original/drive/abandoned_generic_sedan_2_-_game_ready.glb", "opt": "Assets_Optimized/sedan2.glb", "target_size": 4.8, "info": "Sedan 2 | 16.5k->8.0k tris | 15->2 meshes | VRAM 16->4 MiB"},
	{"id": "ghoul_animation", "orig": "Assets_Original/drive/ghoul_animation.glb", "opt": "Assets_Optimized/ghoul_animation.glb", "target_size": 2.0, "info": "Ghoul | 5.0k tris | Skin[94] 4 anims | 0.72->0.53 MiB"},
	{"id": "zombie", "orig": "Assets_Original/drive/zombie.glb", "opt": "Assets_Optimized/zombie.glb", "target_size": 2.0, "info": "Zombie | 109k->8.0k tris | Skin[66] | VRAM 85->5.3 MiB"},
	{"id": "polyart_zombies_pack", "orig": "Assets_Original/drive/polyart_zombies_with_animations_free_pack.glb", "opt": "Assets_Optimized/polyart_zombies_pack.glb", "target_size": 6.0, "info": "Polyart Zombies | 18.8k tris | 10 skins | 1 anim"},
	{"id": "country_house", "orig": "Assets_Original/drive/Дома поселок__country_house.glb", "opt": "Assets_Optimized/country_house.glb", "target_size": 10.0, "info": "Country House | 1361->20 meshes | 87k->78k tris | DS 20->4"},
	{"id": "house", "orig": "Assets_Original/drive/Дома поселок__house.glb", "opt": "Assets_Optimized/house.glb", "target_size": 10.0, "info": "House | 23->5 meshes | VRAM 64->16 MiB | DS 4->1"},
	{"id": "russian_village_house", "orig": "Assets_Original/drive/Дома поселок__russian_village_house.glb", "opt": "Assets_Optimized/russian_village_house.glb", "target_size": 9.0, "info": "Village House | 275 tris | 0.26->0.05 MiB | VRAM 1.3->0.7"},
	{"id": "little_shop", "orig": "Assets_Original/drive/little_shop.glb", "opt": "Assets_Optimized/little_shop.glb", "target_size": 9.5, "info": "Little Shop | 17.8k->10.1k tris | SpecGloss->MR | DS 13->4"},
	{"id": "shopping_mall", "orig": "Assets_Original/drive/shopping_mall.glb", "opt": "Assets_Optimized/shopping_mall.glb", "target_size": 14.0, "info": "Shopping Mall | 13->4 meshes | VRAM 42.8->1.4 MiB | DS 4->1"},
	{"id": "the_gray_house", "orig": "Assets_Original/drive/the_house_in_which..._the_gray_house.glb", "opt": "Assets_Optimized/the_gray_house.glb", "target_size": 14.0, "info": "Gray House | 296->30 meshes | VRay/Cam removed | DS 31->2"},
	{"id": "military_base_2", "orig": "Assets_Original/drive/military_base_2_-_truck_masters_india_simulator.glb", "opt": "Assets_Optimized/military_base_2.glb", "target_size": 16.0, "info": "Military Base 2 | 429->25 meshes | 58k->35k tris | DS 28->7"},
	{"id": "russian_roads_pack", "orig": "Assets_Original/drive/large_modular_pack_of_russian_roads.glb", "opt": "Assets_Optimized/russian_roads_pack.glb", "target_size": 14.0, "info": "Roads Pack | 119->112 meshes | VRAM 85.5->26.8 MiB | DS 12->10"},
	{"id": "traffic_light", "orig": "Assets_Original/drive/traffic_light.glb", "opt": "Assets_Optimized/traffic_light.glb", "target_size": 6.5, "info": "Traffic Light | 43.2k->8.5k tris | VRAM 171->10.7 MiB | DS 10->1"},
	{"id": "russian_city_fence", "orig": "Assets_Original/drive/russian_city_fence.glb", "opt": "Assets_Optimized/russian_city_fence.glb", "target_size": 8.0, "info": "City Fence | 22->2 meshes | 1.5k tris | DS 22->2"},
]

@export var workspace_root_override: String = ""

var _idx: int = 0
var _lod: int = 0
var _overlap: bool = false
var _cull_override: int = 0
var _play_anims: bool = true
var _orig_holder: Node3D
var _opt_holder: Node3D
var _cam: Camera3D
var _hud_label: Label
var _status_label: Label
var _cam_yaw: float = 0.55
var _cam_pitch: float = -0.28
var _cam_dist: float = 16.0
var _dragging: bool = false

func _ready() -> void:
	_setup_stage()
	_setup_hud()
	_load_pair()

func _setup_stage() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.11, 0.13, 0.16)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.78, 0.84)
	env.ambient_light_energy = 0.65
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48.0, 35.0, 0.0)
	sun.light_energy = 1.6
	sun.shadow_enabled = true
	add_child(sun)

	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-20.0, -145.0, 0.0)
	fill.light_color = Color(0.75, 0.84, 1.0)
	fill.light_energy = 0.55
	add_child(fill)

	var floor_mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(80.0, 80.0)
	floor_mi.mesh = plane
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.17, 0.19, 0.22)
	fmat.roughness = 0.88
	floor_mi.material_override = fmat
	add_child(floor_mi)

	_add_pedestal(Vector3(-6.0, 0.04, 0.0), Color(0.22, 0.55, 0.30))
	_add_pedestal(Vector3(6.0, 0.04, 0.0), Color(0.18, 0.48, 0.72))

	_orig_holder = Node3D.new()
	_orig_holder.name = "OriginalHolder"
	_orig_holder.position = Vector3(-6.0, 0.08, 0.0)
	add_child(_orig_holder)

	_opt_holder = Node3D.new()
	_opt_holder.name = "OptimizedHolder"
	_opt_holder.position = Vector3(6.0, 0.08, 0.0)
	add_child(_opt_holder)

	_cam = Camera3D.new()
	_cam.far = 400.0
	add_child(_cam)
	_update_camera()

func _add_pedestal(pos: Vector3, color: Color) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(9.0, 0.08, 9.0)
	mi.mesh = bm
	mi.position = pos
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.75
	mi.material_override = m
	add_child(mi)

func _setup_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)

	var panel := PanelContainer.new()
	panel.position = Vector2(16, 16)
	layer.add_child(panel)

	var vb := VBoxContainer.new()
	panel.add_child(vb)

	_hud_label = Label.new()
	_hud_label.text = "LAST TANK — ASSET QA COMPARISON"
	vb.add_child(_hud_label)

	_status_label = Label.new()
	_status_label.text = "Tab/P: model | L: LOD0-3 | Space: overlap | C: cull mode | A: anim | R: reset cam"
	vb.add_child(_status_label)

func _resolve_path(rel_path: String) -> String:
	var candidates: Array[String] = []
	if workspace_root_override != "":
		candidates.append(workspace_root_override.path_join(rel_path))
	var res_abs := ProjectSettings.globalize_path("res://")
	candidates.append(res_abs.path_join("../../../../").simplify_path().path_join(rel_path))
	candidates.append(res_abs.path_join(rel_path))
	candidates.append(OS.get_executable_path().get_base_dir().path_join(rel_path))
	for c in candidates:
		if FileAccess.file_exists(c):
			return c
	return ""

func _load_glb_normalized(abs_path: String, target_size: float) -> Node3D:
	if abs_path == "" or not FileAccess.file_exists(abs_path):
		return null
	var bytes := FileAccess.get_file_as_bytes(abs_path)
	if bytes.is_empty():
		return null
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_buffer(bytes, abs_path.get_base_dir() + "/", state) != OK:
		return null
	var scene := doc.generate_scene(state) as Node3D
	if scene == null:
		return null
	var bounds := _calc_aabb(scene)
	var max_dim := maxf(0.001, maxf(bounds.size.x, maxf(bounds.size.y, bounds.size.z)))
	var sc := target_size / max_dim
	var center := bounds.position + bounds.size * 0.5
	var pivot := Node3D.new()
	scene.scale = Vector3(sc, sc, sc)
	scene.position = Vector3(-center.x * sc, -bounds.position.y * sc, -center.z * sc)
	pivot.add_child(scene)
	_apply_cull_and_anim(scene)
	return pivot

func _apply_cull_and_anim(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for si in mi.mesh.get_surface_count():
				var mat := mi.get_active_material(si)
				if mat is StandardMaterial3D and _cull_override != 0:
					var dup := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
					dup.cull_mode = BaseMaterial3D.CULL_BACK if _cull_override == 1 else BaseMaterial3D.CULL_DISABLED
					mi.set_surface_override_material(si, dup)
	if node is AnimationPlayer and _play_anims:
		var ap := node as AnimationPlayer
		var list := ap.get_animation_list()
		if not list.is_empty():
			var preferred := list[0]
			for nm in ["walk", "idle", "run", "Take 001", "Action"]:
				if ap.has_animation(nm):
					preferred = nm
					break
			var anim := ap.get_animation(preferred)
			if anim != null:
				anim.loop_mode = Animation.LOOP_LINEAR
			ap.play(preferred)
	for ch in node.get_children():
		_apply_cull_and_anim(ch)

func _calc_aabb(root: Node3D) -> AABB:
	var st := {"ok": false, "min": Vector3.ZERO, "max": Vector3.ZERO}
	_accum_aabb(root, Transform3D.IDENTITY, st)
	if not bool(st["ok"]):
		return AABB(Vector3(-0.5, 0.0, -0.5), Vector3(1.0, 1.0, 1.0))
	var mn: Vector3 = st["min"]
	var mx: Vector3 = st["max"]
	return AABB(mn, mx - mn)

func _accum_aabb(n: Node, px: Transform3D, st: Dictionary) -> void:
	var xf := px * (n as Node3D).transform if n is Node3D else px
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		var a := (n as MeshInstance3D).mesh.get_aabb()
		for ix in 2:
			for iy in 2:
				for iz in 2:
					var p := xf * Vector3(a.position.x + a.size.x * ix, a.position.y + a.size.y * iy, a.position.z + a.size.z * iz)
					if not bool(st["ok"]):
						st["ok"] = true; st["min"] = p; st["max"] = p
					else:
						var mn: Vector3 = st["min"]; var mx: Vector3 = st["max"]
						st["min"] = Vector3(minf(mn.x, p.x), minf(mn.y, p.y), minf(mn.z, p.z))
						st["max"] = Vector3(maxf(mx.x, p.x), maxf(mx.y, p.y), maxf(mx.z, p.z))
	for ch in n.get_children():
		_accum_aabb(ch, xf, st)

func _clear_holder(h: Node3D) -> void:
	for ch in h.get_children():
		ch.queue_free()

func _load_pair() -> void:
	_clear_holder(_orig_holder)
	_clear_holder(_opt_holder)
	var item: Dictionary = MODELS[_idx]
	var orig_path := _resolve_path(String(item["orig"]))
	var lod_rel := "Assets_LOD/%s/%s_LOD%d.glb" % [item["id"], item["id"], _lod]
	var opt_path := _resolve_path(lod_rel if _lod > 0 else String(item["opt"]))
	if opt_path == "":
		opt_path = _resolve_path(String(item["opt"]))

	var orig_node := _load_glb_normalized(orig_path, float(item["target_size"]))
	var opt_node := _load_glb_normalized(opt_path, float(item["target_size"]))
	if orig_node != null:
		_orig_holder.add_child(orig_node)
	if opt_node != null:
		_opt_holder.add_child(opt_node)

	_orig_holder.position = Vector3.ZERO if _overlap else Vector3(-6.0, 0.08, 0.0)
	_opt_holder.position = Vector3.ZERO if _overlap else Vector3(6.0, 0.08, 0.0)

	var cull_txt := "DEFAULT" if _cull_override == 0 else ("FORCE CULL_BACK" if _cull_override == 1 else "FORCE CULL_DISABLED")
	_hud_label.text = "[%d/%d] %s | LOD%d | %s | Cull: %s | Overlap: %s" % [
		_idx + 1, MODELS.size(), item["info"], _lod,
		"OK" if (orig_node != null and opt_node != null) else "CHECK PATH",
		cull_txt, str(_overlap)
	]

func _update_camera() -> void:
	var target := Vector3(0.0, 2.0, 0.0)
	var basis := Basis(Vector3.UP, _cam_yaw) * Basis(Vector3.RIGHT, _cam_pitch)
	_cam.position = target + basis * Vector3(0.0, 0.0, _cam_dist)
	_cam.look_at(target, Vector3.UP)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			_dragging = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_cam_dist = maxf(3.0, _cam_dist - 1.5); _update_camera()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_cam_dist = minf(60.0, _cam_dist + 1.5); _update_camera()
	elif event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		_cam_yaw -= mm.relative.x * 0.008
		_cam_pitch = clampf(_cam_pitch - mm.relative.y * 0.008, -1.2, 0.25)
		_update_camera()
	elif event is InputEventKey and event.pressed and not event.echo:
		var k := (event as InputEventKey).keycode
		if k == KEY_TAB:
			_idx = (_idx + 1) % MODELS.size(); _load_pair()
		elif k == KEY_P:
			_idx = (_idx - 1 + MODELS.size()) % MODELS.size(); _load_pair()
		elif k == KEY_L:
			_lod = (_lod + 1) % 4; _load_pair()
		elif k == KEY_SPACE:
			_overlap = not _overlap; _load_pair()
		elif k == KEY_C:
			_cull_override = (_cull_override + 1) % 3; _load_pair()
		elif k == KEY_A:
			_play_anims = not _play_anims; _load_pair()
		elif k == KEY_R:
			_cam_yaw = 0.55; _cam_pitch = -0.28; _cam_dist = 16.0; _update_camera()
