extends Node

# Persistent user settings and future progression store (autoloaded as SaveManager).
const SAVE_PATH := "user://save_v1.json"
const BACKUP_PATH := "user://save_v1.bak.json"
const TMP_PATH := "user://save_v1.tmp.json"
const SCHEMA_VERSION: int = 1

var data: Dictionary = {}
var loaded_ok: bool = false
var save_write_count: int = 0

# Settings changes (pinch-zoom, sliders) arrive in bursts; writing the whole
# JSON file on every event stalls the frame. Writes are debounced and
# flushed on pause/close and by ProgressionManager.flush_save().
const SAVE_DEBOUNCE_SEC := 0.75
var _pending_save: bool = false
var _save_debounce_timer: float = 0.0

func _ready() -> void:
	load_data()

func _default_data() -> Dictionary:
	return {
		"schema_version": SCHEMA_VERSION,
		"settings": {
			"muted": false,
			"aim_sens": 1.0,
			"zoom_dist": 34.0,
			"weather_mode": "clear",
			"graphics_quality": "medium",
			"control_scheme": "arrows",
			"haptics": true,
			"haptics_enabled": true,
			"hud_opacity": 0.94,
			"vol_sfx": 0.85,
			"vol_ambient": 0.65,
			"vol_ui": 0.80,
		},
		"progression": {
			"credits": 0,
			"scrap": 0,
			"xp": 0,
			"selected_vehicle": "btr80a",
			"unlocked_vehicles": ["btr80a", "abrams"],
			"vehicle_upgrades": {},
			"base_upgrades": {
				"armory": 0,
				"repair_bay": 0,
				"comms_hq": 0,
				"barracks": 0,
			},
			"mission_ranks": {},
			"total_kills": 0,
			"total_rams": 0,
		},
	}

func load_data() -> void:
	data = _default_data()
	loaded_ok = false
	var parsed := _try_read_json(SAVE_PATH)
	if parsed.is_empty():
		parsed = _try_read_json(BACKUP_PATH)
	if not parsed.is_empty():
		_merge_into_defaults(parsed)
		loaded_ok = true

func _try_read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var txt := f.get_as_text()
	f.close()
	if txt.is_empty():
		return {}
	var json := JSON.new()
	var err := json.parse(txt)
	if err != OK:
		push_warning("SaveManager: failed to parse %s (err=%d)" % [path, err])
		return {}
	if json.data is Dictionary:
		return json.data as Dictionary
	return {}

func _merge_into_defaults(src: Dictionary) -> void:
	if src.has("settings") and src["settings"] is Dictionary:
		var dst_s: Dictionary = data["settings"]
		var src_s: Dictionary = src["settings"]
		for k in dst_s.keys():
			if src_s.has(k):
				dst_s[k] = src_s[k]
	if src.has("progression") and src["progression"] is Dictionary:
		var dst_p: Dictionary = data["progression"]
		var src_p: Dictionary = src["progression"]
		for k in dst_p.keys():
			if src_p.has(k):
				dst_p[k] = src_p[k]
	data["schema_version"] = SCHEMA_VERSION

func _process(dt: float) -> void:
	if _pending_save:
		_save_debounce_timer += dt
		if _save_debounce_timer >= SAVE_DEBOUNCE_SEC:
			flush_pending_save()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		flush_pending_save()

func schedule_save() -> void:
	_pending_save = true
	_save_debounce_timer = 0.0

func flush_pending_save() -> void:
	if _pending_save:
		save_data()

func save_data() -> bool:
	_pending_save = false
	_save_debounce_timer = 0.0
	save_write_count += 1
	data["schema_version"] = SCHEMA_VERSION
	var txt := JSON.stringify(data, "\t")
	var f := FileAccess.open(TMP_PATH, FileAccess.WRITE)
	if f == null:
		push_warning("SaveManager: cannot open temp file for writing")
		return false
	f.store_string(txt)
	f.flush()
	f.close()

	var dir := DirAccess.open("user://")
	if dir != null:
		if FileAccess.file_exists(SAVE_PATH):
			if FileAccess.file_exists(BACKUP_PATH):
				dir.remove(BACKUP_PATH.get_file())
			dir.rename(SAVE_PATH.get_file(), BACKUP_PATH.get_file())
		var ren_err := dir.rename(TMP_PATH.get_file(), SAVE_PATH.get_file())
		if ren_err == OK:
			return true

	# Fallback direct write if rename is unavailable
	var f2 := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f2 == null:
		return false
	f2.store_string(txt)
	f2.flush()
	f2.close()
	return true

func get_setting(key: String, default_val: Variant = null) -> Variant:
	var s: Dictionary = data.get("settings", {})
	return s.get(key, default_val)

# flush_now is kept for call-site compatibility; settings writes are always
# debounced (see SAVE_DEBOUNCE_SEC) and flushed on pause/close/flush_save().
func set_setting(key: String, val: Variant, flush_now: bool = true) -> void:
	if not data.has("settings") or not (data["settings"] is Dictionary):
		data["settings"] = {}
	(data["settings"] as Dictionary)[key] = val
	schedule_save()
	var bus := get_node_or_null("/root/EventBus")
	if bus != null:
		bus.emit_signal("settings_changed", key, val)

func reset_progression() -> void:
	var def := _default_data()
	data["progression"] = def["progression"]
	save_data()
