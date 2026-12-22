extends Node3D
class_name VisualQALab

# Standalone Mobile-First Visual QA Laboratory for Last Tank (Godot 4.8, GL Compatibility).
# Compares Original (green pedestal) vs Optimized / UVFixed / LOD0-3 (blue pedestal).
# Controls (Android Touch): 1-finger orbit | 2-finger pinch zoom & vertical pan | double-tap reset
# Controls (Desktop): Tab/P model | L LOD | U UVFixed | Space overlap | C cull | A anim | G light | T spin | R reset

const MANIFEST_PATH := "res://qa_assets/qa_manifest.json"
const LIGHT_NAMES := ["Студия", "День", "Контраст"]
const CULL_NAMES := ["Авто", "Back", "2S"]

var _models: Array = []
var _results: Dictionary = {}
var _idx: int = 0
var _lod: int = 0
var _use_uvfixed: bool = true
var _overlap: bool = false
var _cull_override: int = 0
var _play_anims: bool = true
var _light_preset: int = 0
var _turntable: bool = false

var _env: Environment
var _sun: DirectionalLight3D
var _fill: DirectionalLight3D
var _orig_pedestal: MeshInstance3D
var _opt_pedestal: MeshInstance3D
var _orig_holder: Node3D
var _opt_holder: Node3D
var _cam: Camera3D
var _hud: QAHud

var _cam_yaw: float = 0.55
var _cam_pitch: float = -0.26
var _cam_dist: float = 16.0
var _cam_target_y: float = 2.0
var _dragging_mouse: bool = false
var _touches: Dictionary = {}
var _prev_pinch_dist: float = 0.0
var _prev_two_center: Vector2 = Vector2.ZERO
var _last_tap_ms: int = 0

var _fps_accum: float = 0.0
var _fps_frames: int = 0
var _asset_fps_sum: float = 0.0
var _asset_fps_samples: int = 0
var _asset_fps_min: float = 9999.0
var _asset_ms_sum: float = 0.0
var _last_opt_stats: Dictionary = {}
var _last_metrics: String = ""

func _ready() -> void:
	_setup_stage()
	_hud = QAHud.new()
	add_child(_hud)
	_connect_hud()
	_results = QAMetrics.load_results()
	_load_manifest()
	if not _models.is_empty():
		_hud.populate_models(_models)
		_load_pair()
	else:
		print("[QA_LAB] ERROR: qa_manifest.json is empty or missing!")

func _setup_stage() -> void:
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)

	_sun = DirectionalLight3D.new()
	_sun.shadow_enabled = true
	add_child(_sun)

	_fill = DirectionalLight3D.new()
	add_child(_fill)

	var floor_mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(90.0, 90.0)
	floor_mi.mesh = plane
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.16, 0.18, 0.21)
	fmat.roughness = 0.90
	floor_mi.material_override = fmat
	add_child(floor_mi)

	_orig_pedestal = _add_pedestal(Vector3(-6.0, 0.04, 0.0), Color(0.18, 0.56, 0.30))
	_opt_pedestal = _add_pedestal(Vector3(6.0, 0.04, 0.0), Color(0.16, 0.48, 0.76))

	_orig_holder = Node3D.new()
	_orig_holder.name = "OriginalHolder"
	_orig_holder.position = Vector3(-6.0, 0.08, 0.0)
	add_child(_orig_holder)

	_opt_holder = Node3D.new()
	_opt_holder.name = "OptimizedHolder"
	_opt_holder.position = Vector3(6.0, 0.08, 0.0)
	add_child(_opt_holder)

	_cam = Camera3D.new()
	_cam.far = 450.0
	add_child(_cam)

	_apply_lighting()
	_update_camera()

func _add_pedestal(pos: Vector3, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(9.0, 0.08, 9.0)
	mi.mesh = bm
	mi.position = pos
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.78
	mi.material_override = m
	add_child(mi)
	return mi

func _connect_hud() -> void:
	_hud.prev_pressed.connect(func() -> void: _step_model(-1))
	_hud.next_pressed.connect(func() -> void: _step_model(1))
	_hud.mode_toggled.connect(func() -> void: _overlap = not _overlap; _load_pair())
	_hud.variant_toggled.connect(func() -> void: _use_uvfixed = not _use_uvfixed; _load_pair())
	_hud.lod_cycled.connect(func() -> void: _lod = (_lod + 1) % 4; _load_pair())
	_hud.cull_cycled.connect(func() -> void: _cull_override = (_cull_override + 1) % 3; _load_pair())
	_hud.anim_toggled.connect(func() -> void: _play_anims = not _play_anims; _load_pair())
	_hud.light_cycled.connect(func() -> void: _light_preset = (_light_preset + 1) % 3; _apply_lighting(); _refresh_hud_only())
	_hud.turntable_toggled.connect(func() -> void: _turntable = not _turntable; _refresh_hud_only())
	_hud.reset_cam_pressed.connect(_reset_camera)
	_hud.drawer_toggled.connect(func() -> void: _hud.toggle_drawer())
	_hud.model_selected.connect(func(i: int) -> void: _idx = clampi(i, 0, maxi(0, _models.size() - 1)); _hud.toggle_drawer(); _load_pair())
	_hud.verdict_selected.connect(_set_status)
	_hud.note_saved.connect(_set_note)
	_hud.quick_tag_pressed.connect(_append_quick_tag)
	_hud.export_report_pressed.connect(_export_report)

func _load_manifest() -> void:
	var path: String = MANIFEST_PATH
	if not FileAccess.file_exists(path):
		var fallback := "user://qa_assets/qa_manifest.json"
		if FileAccess.file_exists(fallback):
			path = fallback
		else:
			return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Dictionary:
		var list: Variant = (parsed as Dictionary).get("models", [])
		if list is Array:
			_models = list as Array

func _resolve_glb_path(res_path: String) -> String:
	if res_path.is_empty():
		return ""
	if FileAccess.file_exists(res_path):
		return res_path
	if res_path.begins_with("res://"):
		var user_alt := "user://" + res_path.substr(6)
		if FileAccess.file_exists(user_alt):
			return user_alt
	return ""

func _load_glb_normalized(path: String, target_size: float) -> Node3D:
	if path.is_empty():
		return null
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
	if bytes.is_empty():
		return null
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var err: int = doc.append_from_buffer(bytes, "", state)
	if err != OK:
		printerr("[QA_LAB] GLTF append failed (%d): %s" % [err, path])
		return null
	var scene := doc.generate_scene(state) as Node3D
	if scene == null:
		return null
	var bounds: AABB = QAMetrics.calc_aabb(scene)
	var max_dim: float = maxf(0.001, maxf(bounds.size.x, maxf(bounds.size.y, bounds.size.z)))
	var sc: float = target_size / max_dim
	var center: Vector3 = bounds.position + bounds.size * 0.5
	var pivot := Node3D.new()
	scene.scale = Vector3(sc, sc, sc)
	scene.position = Vector3(-center.x * sc, -bounds.position.y * sc, -center.z * sc)
	pivot.add_child(scene)
	_apply_cull_and_anim(scene)
	return pivot

func _apply_cull_and_anim(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null and _cull_override != 0:
			for si in mi.mesh.get_surface_count():
				var mat: Material = mi.get_active_material(si)
				if mat is StandardMaterial3D:
					var dup := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
					dup.cull_mode = BaseMaterial3D.CULL_BACK if _cull_override == 1 else BaseMaterial3D.CULL_DISABLED
					mi.set_surface_override_material(si, dup)
	elif node is AnimationPlayer and _play_anims:
		var ap := node as AnimationPlayer
		var list: PackedStringArray = ap.get_animation_list()
		if not list.is_empty():
			var preferred: String = list[0]
			for nm in ["walk", "idle", "run", "Take 001", "Action"]:
				if ap.has_animation(nm):
					preferred = nm
					break
			var anim: Animation = ap.get_animation(preferred)
			if anim != null:
				anim.loop_mode = Animation.LOOP_LINEAR
			ap.play(preferred)
	for ch in node.get_children():
		_apply_cull_and_anim(ch)

func _clear_holder(h: Node3D) -> void:
	for ch in h.get_children():
		h.remove_child(ch)
		ch.queue_free()

func _pick_right_path(item: Dictionary) -> Dictionary:
	var has_uvf: bool = not str(item.get("uvfixed", "")).is_empty()
	if has_uvf and _use_uvfixed:
		var ulods: Array = item.get("uvfixed_lods", [])
		if _lod < ulods.size():
			return {"path": str(ulods[_lod]), "label": "UVFixed"}
		return {"path": str(item["uvfixed"]), "label": "UVFixed"}
	var lods: Array = item.get("lods", [])
	if _lod < lods.size():
		return {"path": str(lods[_lod]), "label": "OPT"}
	return {"path": str(item.get("opt", "")), "label": "OPT"}

func _reset_asset_fps_stats() -> void:
	_asset_fps_sum = 0.0
	_asset_fps_samples = 0
	_asset_fps_min = 9999.0
	_asset_ms_sum = 0.0

func _load_pair() -> void:
	if _models.is_empty():
		return
	_clear_holder(_orig_holder)
	_clear_holder(_opt_holder)
	_reset_asset_fps_stats()

	var item: Dictionary = _models[_idx]
	var orig_path: String = _resolve_glb_path(str(item.get("orig", "")))
	var right_pick: Dictionary = _pick_right_path(item)
	var opt_path: String = _resolve_glb_path(str(right_pick["path"]))

	var tsize: float = float(item.get("target_size", 6.0))
	var orig_node: Node3D = _load_glb_normalized(orig_path, tsize)
	var opt_node: Node3D = _load_glb_normalized(opt_path, tsize)
	if orig_node != null:
		_orig_holder.add_child(orig_node)
	if opt_node != null:
		_opt_holder.add_child(opt_node)

	var sep: float = 0.0 if _overlap else 6.0
	_orig_holder.position = Vector3(-sep, 0.08, 0.0)
	_opt_holder.position = Vector3(sep, 0.08, 0.0)
	_orig_pedestal.visible = not _overlap
	_opt_pedestal.visible = not _overlap

	var s_orig: Dictionary = QAMetrics.measure_node(orig_node) if orig_node != null else {}
	var s_opt: Dictionary = QAMetrics.measure_node(opt_node) if opt_node != null else {}
	_last_opt_stats = s_opt
	_last_metrics = _format_metrics(item, s_orig, s_opt, str(right_pick["label"]), orig_node != null, opt_node != null)
	_refresh_hud_only()

func _format_metrics(item: Dictionary, o: Dictionary, p: Dictionary, r_lbl: String, o_ok: bool, p_ok: bool) -> String:
	var orig_mb: String = QAMetrics.fmt_mb(int(item.get("orig_bytes", 0)))
	var opt_mb: String = QAMetrics.fmt_mb(int(item.get("opt_bytes", 0)))
	var left_str: String = "ORIG [зелёный]: %s" % ("ОШИБКА" if not o_ok else "%s tris • %d меш • %d мат • %d DS • %s" % [
		QAMetrics.fmt_k(int(o.get("tris", 0))), int(o.get("meshes", 0)), int(o.get("mats", 0)), int(o.get("ds", 0)), orig_mb
	])
	var right_str: String = "%s LOD%d [синий]: %s" % [r_lbl, _lod, "ОШИБКА" if not p_ok else "%s tris • %d меш • %d мат • %d DS • %d ск • %d ан • %s" % [
		QAMetrics.fmt_k(int(p.get("tris", 0))), int(p.get("meshes", 0)), int(p.get("mats", 0)), int(p.get("ds", 0)), int(p.get("skels", 0)), int(p.get("anims", 0)), opt_mb
	]]
	return left_str + "\n" + right_str

func _refresh_hud_only() -> void:
	if _models.is_empty():
		return
	var item: Dictionary = _models[_idx]
	var has_uvf: bool = not str(item.get("uvfixed", "")).is_empty()
	var var_lbl: String = ("UVFixed" if (_use_uvfixed and has_uvf) else "OPT")
	_hud.update_state(
		_idx, _models.size(), str(item.get("title", item["id"])), str(item.get("category", "")),
		_last_metrics, _overlap, var_lbl, has_uvf, _lod, CULL_NAMES[_cull_override],
		_play_anims, LIGHT_NAMES[_light_preset], _turntable, _results, _models
	)

func _step_model(delta: int) -> void:
	if _models.is_empty():
		return
	_idx = (_idx + delta + _models.size()) % _models.size()
	_load_pair()

func _ensure_record(mid: String) -> Dictionary:
	if not _results.has(mid) or not (_results[mid] is Dictionary):
		_results[mid] = {"status": QAMetrics.STATUS_NOT_TESTED, "notes": ""}
	return _results[mid] as Dictionary

func _stamp_current_telemetry(rec: Dictionary) -> void:
	var item: Dictionary = _models[_idx]
	var has_uvf: bool = not str(item.get("uvfixed", "")).is_empty()
	rec["asset_version"] = "UVFixed" if (_use_uvfixed and has_uvf) else "OPT"
	rec["lod"] = "LOD%d" % _lod
	rec["tris"] = int(_last_opt_stats.get("tris", 0))
	rec["meshes"] = int(_last_opt_stats.get("meshes", 0))
	rec["mats"] = int(_last_opt_stats.get("mats", 0))
	rec["ds"] = int(_last_opt_stats.get("ds", 0))
	if _asset_fps_samples > 0:
		rec["fps_avg"] = _asset_fps_sum / float(_asset_fps_samples)
		rec["fps_min"] = _asset_fps_min
		rec["frame_ms_avg"] = _asset_ms_sum / float(_asset_fps_samples)

func _set_status(status: String) -> void:
	if _models.is_empty():
		return
	var mid: String = str((_models[_idx] as Dictionary)["id"])
	var rec := _ensure_record(mid)
	rec["status"] = status
	_stamp_current_telemetry(rec)
	QAMetrics.save_results(_results)
	print("[QA_LAB] STATUS %s = %s (%s LOD%d)" % [mid, status, str(rec["asset_version"]), _lod])
	_refresh_hud_only()

func _set_note(text: String) -> void:
	if _models.is_empty():
		return
	var mid: String = str((_models[_idx] as Dictionary)["id"])
	var rec := _ensure_record(mid)
	rec["notes"] = text
	QAMetrics.save_results(_results)

func _append_quick_tag(tag: String) -> void:
	if _models.is_empty():
		return
	var mid: String = str((_models[_idx] as Dictionary)["id"])
	var rec := _ensure_record(mid)
	var cur: String = str(rec.get("notes", "")).strip_edges()
	rec["notes"] = tag if cur.is_empty() else (cur + "; " + tag)
	QAMetrics.save_results(_results)
	_refresh_hud_only()

func _export_report() -> void:
	var res: Dictionary = QAMetrics.export_reports(_models, _results)
	var md_text: String = str(res.get("md_text", ""))
	if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
		DisplayServer.clipboard_set(md_text)
	print("[QA_LAB] === EXPORTED PHASE 15 REPORT ===")
	print(md_text)
	var msg: String = "Сохранено: PASS=%d FAIL=%d NT=%d | Буфер обмена: ОК\n%s" % [
		int(res["pass"]), int(res["fail"]), int(res["not_tested"]), str(res["md_path"])
	] if bool(res["ok"]) else "Ошибка сохранения отчёта (см. logcat)"
	_hud.set_export_status(msg)

func _apply_lighting() -> void:
	if _light_preset == 0: # Студия
		_env.background_color = Color(0.11, 0.13, 0.16)
		_env.ambient_light_color = Color(0.76, 0.80, 0.86)
		_env.ambient_light_energy = 0.65
		_sun.rotation_degrees = Vector3(-48.0, 35.0, 0.0)
		_sun.light_color = Color(1.0, 0.98, 0.94)
		_sun.light_energy = 1.6
		_fill.rotation_degrees = Vector3(-20.0, -145.0, 0.0)
		_fill.light_color = Color(0.72, 0.84, 1.0)
		_fill.light_energy = 0.6
	elif _light_preset == 1: # День
		_env.background_color = Color(0.42, 0.56, 0.72)
		_env.ambient_light_color = Color(0.82, 0.88, 0.98)
		_env.ambient_light_energy = 0.85
		_sun.rotation_degrees = Vector3(-62.0, 22.0, 0.0)
		_sun.light_color = Color(1.0, 0.97, 0.90)
		_sun.light_energy = 2.0
		_fill.rotation_degrees = Vector3(-18.0, -160.0, 0.0)
		_fill.light_color = Color(0.75, 0.86, 1.0)
		_fill.light_energy = 0.45
	else: # Контраст / закат
		_env.background_color = Color(0.10, 0.08, 0.11)
		_env.ambient_light_color = Color(0.36, 0.34, 0.48)
		_env.ambient_light_energy = 0.42
		_sun.rotation_degrees = Vector3(-18.0, 68.0, 0.0)
		_sun.light_color = Color(1.0, 0.68, 0.42)
		_sun.light_energy = 2.2
		_fill.rotation_degrees = Vector3(-28.0, -120.0, 0.0)
		_fill.light_color = Color(0.45, 0.62, 1.0)
		_fill.light_energy = 0.55

func _reset_camera() -> void:
	_cam_yaw = 0.55
	_cam_pitch = -0.26
	_cam_dist = 16.0
	_cam_target_y = 2.0
	_update_camera()

func _update_camera() -> void:
	var target := Vector3(0.0, _cam_target_y, 0.0)
	var basis := Basis(Vector3.UP, _cam_yaw) * Basis(Vector3.RIGHT, _cam_pitch)
	_cam.position = target + basis * Vector3(0.0, 0.0, _cam_dist)
	_cam.look_at(target, Vector3.UP)

func _process(delta: float) -> void:
	if _turntable:
		_cam_yaw += delta * 0.42
		_update_camera()
	_fps_accum += delta
	_fps_frames += 1
	if _fps_accum >= 0.35:
		var fps: float = float(_fps_frames) / _fps_accum
		var ms: float = (_fps_accum / float(_fps_frames)) * 1000.0
		_hud.update_fps(fps, ms)
		_asset_fps_sum += fps
		_asset_ms_sum += ms
		_asset_fps_samples += 1
		if fps < _asset_fps_min:
			_asset_fps_min = fps
		_fps_accum = 0.0
		_fps_frames = 0

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			_touches[st.index] = st.position
			if _touches.size() == 1:
				var now := Time.get_ticks_msec()
				if now - _last_tap_ms < 280:
					_reset_camera()
				_last_tap_ms = now
			elif _touches.size() == 2:
				var pts: Array = _touches.values()
				var p0: Vector2 = pts[0]
				var p1: Vector2 = pts[1]
				_prev_pinch_dist = p0.distance_to(p1)
				_prev_two_center = (p0 + p1) * 0.5
		else:
			_touches.erase(st.index)
			if _touches.size() < 2:
				_prev_pinch_dist = 0.0
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		_touches[sd.index] = sd.position
		if _touches.size() == 1:
			_cam_yaw -= sd.relative.x * 0.0065
			_cam_pitch = clampf(_cam_pitch - sd.relative.y * 0.0065, -1.25, 0.25)
			_update_camera()
		elif _touches.size() >= 2:
			var pts: Array = _touches.values()
			var p0: Vector2 = pts[0]
			var p1: Vector2 = pts[1]
			var d: float = p0.distance_to(p1)
			var center: Vector2 = (p0 + p1) * 0.5
			if _prev_pinch_dist > 1.0:
				var ratio: float = _prev_pinch_dist / maxf(1.0, d)
				_cam_dist = clampf(_cam_dist * ratio, 3.0, 65.0)
				_cam_target_y = clampf(_cam_target_y + (center.y - _prev_two_center.y) * 0.015, 0.3, 12.0)
				_update_camera()
			_prev_pinch_dist = d
			_prev_two_center = center
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if mb.button_index == MOUSE_BUTTON_RIGHT or mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging_mouse = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_cam_dist = maxf(3.0, _cam_dist - 1.5)
			_update_camera()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_cam_dist = minf(65.0, _cam_dist + 1.5)
			_update_camera()
	elif event is InputEventMouseMotion and _dragging_mouse:
		var mm := event as InputEventMouseMotion
		if mm.device == InputEvent.DEVICE_ID_EMULATION:
			return
		_cam_yaw -= mm.relative.x * 0.007
		_cam_pitch = clampf(_cam_pitch - mm.relative.y * 0.007, -1.25, 0.25)
		_update_camera()
	elif event is InputEventKey and event.pressed and not event.echo:
		var k: int = (event as InputEventKey).keycode
		if k == KEY_TAB: _step_model(1)
		elif k == KEY_P: _step_model(-1)
		elif k == KEY_L: _lod = (_lod + 1) % 4; _load_pair()
		elif k == KEY_U: _use_uvfixed = not _use_uvfixed; _load_pair()
		elif k == KEY_SPACE: _overlap = not _overlap; _load_pair()
		elif k == KEY_C: _cull_override = (_cull_override + 1) % 3; _load_pair()
		elif k == KEY_A: _play_anims = not _play_anims; _load_pair()
		elif k == KEY_G: _light_preset = (_light_preset + 1) % 3; _apply_lighting(); _refresh_hud_only()
		elif k == KEY_T: _turntable = not _turntable; _refresh_hud_only()
		elif k == KEY_R: _reset_camera()
