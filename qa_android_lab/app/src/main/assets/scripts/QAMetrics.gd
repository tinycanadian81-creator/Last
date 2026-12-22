extends RefCounted
class_name QAMetrics

# Live mesh/material/triangle/skeleton/animation stats + offline 3-state QA reporting (no personal info).

const QA_VERSION := "1.1-qa"
const RESULTS_PATH := "user://qa_results.json"
const REPORT_MD_PATH := "user://PHASE15_QA_REPORT.md"
const REPORT_JSON_PATH := "user://PHASE15_QA_REPORT.json"

const STATUS_PASS := "PASS"
const STATUS_FAIL := "FAIL"
const STATUS_NOT_TESTED := "NOT TESTED"

static func calc_aabb(root: Node3D) -> AABB:
	var st := {"ok": false, "min": Vector3.ZERO, "max": Vector3.ZERO}
	_accum_aabb(root, Transform3D.IDENTITY, st)
	if not bool(st["ok"]):
		return AABB(Vector3(-0.5, 0.0, -0.5), Vector3(1.0, 1.0, 1.0))
	var mn: Vector3 = st["min"]
	var mx: Vector3 = st["max"]
	return AABB(mn, mx - mn)

static func _accum_aabb(n: Node, px: Transform3D, st: Dictionary) -> void:
	var xf: Transform3D = px * (n as Node3D).transform if n is Node3D else px
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		var a: AABB = (n as MeshInstance3D).mesh.get_aabb()
		for ix in 2:
			for iy in 2:
				for iz in 2:
					var p: Vector3 = xf * Vector3(
						a.position.x + a.size.x * float(ix),
						a.position.y + a.size.y * float(iy),
						a.position.z + a.size.z * float(iz)
					)
					if not bool(st["ok"]):
						st["ok"] = true
						st["min"] = p
						st["max"] = p
					else:
						var mn: Vector3 = st["min"]
						var mx: Vector3 = st["max"]
						st["min"] = Vector3(minf(mn.x, p.x), minf(mn.y, p.y), minf(mn.z, p.z))
						st["max"] = Vector3(maxf(mx.x, p.x), maxf(mx.y, p.y), maxf(mx.z, p.z))
	for ch in n.get_children():
		_accum_aabb(ch, xf, st)

static func measure_node(root: Node) -> Dictionary:
	var mats: Dictionary = {}
	var st := {
		"meshes": 0,
		"surfaces": 0,
		"tris": 0,
		"mats": 0,
		"ds": 0,
		"skels": 0,
		"anims": 0,
	}
	_walk_stats(root, st, mats)
	st["mats"] = mats.size()
	var ds_count := 0
	for k in mats.keys():
		if bool(mats[k]):
			ds_count += 1
	st["ds"] = ds_count
	return st

static func _walk_stats(n: Node, st: Dictionary, mats: Dictionary) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		if mi.mesh != null:
			st["meshes"] = int(st["meshes"]) + 1
			var sc: int = mi.mesh.get_surface_count()
			st["surfaces"] = int(st["surfaces"]) + sc
			for s in sc:
				var arr: Array = mi.mesh.surface_get_arrays(s)
				if arr.size() > Mesh.ARRAY_INDEX and arr[Mesh.ARRAY_INDEX] != null:
					var idxs: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
					st["tris"] = int(st["tris"]) + idxs.size() / 3
				elif arr.size() > Mesh.ARRAY_VERTEX and arr[Mesh.ARRAY_VERTEX] != null:
					var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
					st["tris"] = int(st["tris"]) + verts.size() / 3
				var mat: Material = mi.get_active_material(s)
				if mat != null:
					var key: String = mat.resource_name if not mat.resource_name.is_empty() else str(mat.get_instance_id())
					var is_ds: bool = (mat is BaseMaterial3D and (mat as BaseMaterial3D).cull_mode == BaseMaterial3D.CULL_DISABLED)
					if not mats.has(key) or is_ds:
						mats[key] = is_ds
	elif n is Skeleton3D:
		st["skels"] = int(st["skels"]) + 1
	elif n is AnimationPlayer:
		st["anims"] = int(st["anims"]) + (n as AnimationPlayer).get_animation_list().size()
	for ch in n.get_children():
		_walk_stats(ch, st, mats)

static func fmt_k(val: int) -> String:
	if val >= 1000000:
		return "%.2fM" % (float(val) / 1000000.0)
	if val >= 1000:
		return "%.1fk" % (float(val) / 1000.0)
	return str(val)

static func fmt_mb(bytes_val: int) -> String:
	return "%.2f MiB" % (float(bytes_val) / 1048576.0)

static func get_device_info() -> Dictionary:
	return {
		"device_model": OS.get_model_name(),
		"os_platform": OS.get_name(),
		"os_version": OS.get_version(),
		"qa_version": QA_VERSION,
		"renderer": "GL Compatibility / OpenGL ES 3.0",
	}

static func load_results() -> Dictionary:
	if not FileAccess.file_exists(RESULTS_PATH):
		return {}
	var txt: String = FileAccess.get_file_as_string(RESULTS_PATH)
	var parsed: Variant = JSON.parse_string(txt)
	if parsed is Dictionary:
		var root := parsed as Dictionary
		if root.has("assets") and root["assets"] is Dictionary:
			return root["assets"] as Dictionary
		return root
	return {}

static func get_status(results: Dictionary, asset_id: String) -> String:
	if results.has(asset_id) and results[asset_id] is Dictionary:
		var s: String = str((results[asset_id] as Dictionary).get("status", STATUS_NOT_TESTED))
		if s == STATUS_PASS or s == STATUS_FAIL or s == STATUS_NOT_TESTED:
			return s
	return STATUS_NOT_TESTED

static func get_notes(results: Dictionary, asset_id: String) -> String:
	if results.has(asset_id) and results[asset_id] is Dictionary:
		return str((results[asset_id] as Dictionary).get("notes", ""))
	return ""

static func save_results(results: Dictionary) -> bool:
	var payload := {
		"device": get_device_info(),
		"saved_at_unix": Time.get_unix_time_from_system(),
		"assets": results,
	}
	var f := FileAccess.open(RESULTS_PATH, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(payload, "  "))
	f.close()
	return true

static func export_reports(models: Array, results: Dictionary) -> Dictionary:
	var dev := get_device_info()
	var lines: Array[String] = []
	lines.append("# LAST TANK VISUAL QA LAB — DEVICE REPORT")
	lines.append("")
	lines.append("- **Device:** %s" % str(dev["device_model"]))
	lines.append("- **OS:** %s %s" % [str(dev["os_platform"]), str(dev["os_version"])])
	lines.append("- **QA Version:** %s" % QA_VERSION)
	lines.append("- **Renderer:** %s" % str(dev["renderer"]))
	lines.append("")
	lines.append("| # | Asset | Version | LOD | Status | Avg FPS | Min FPS | Avg ms | Tris | Notes |")
	lines.append("|---|---|---|---|---|---:|---:|---:|---:|---|")

	var rows: Array = []
	var pass_c := 0
	var fail_c := 0
	var nt_c := 0
	for i in models.size():
		var item: Dictionary = models[i]
		var mid: String = str(item["id"])
		var mname: String = str(item.get("title", mid))
		var rec: Dictionary = results[mid] if (results.has(mid) and results[mid] is Dictionary) else {}
		var st: String = get_status(results, mid)
		if st == STATUS_PASS: pass_c += 1
		elif st == STATUS_FAIL: fail_c += 1
		else: nt_c += 1
		var ver: String = str(rec.get("asset_version", "OPT"))
		var lod: String = str(rec.get("lod", "LOD0"))
		var favg: String = "%.1f" % float(rec["fps_avg"]) if rec.has("fps_avg") and float(rec["fps_avg"]) > 0.0 else "-"
		var fmin: String = "%.1f" % float(rec["fps_min"]) if rec.has("fps_min") and float(rec["fps_min"]) > 0.0 else "-"
		var fms: String = "%.1f" % float(rec["frame_ms_avg"]) if rec.has("frame_ms_avg") and float(rec["frame_ms_avg"]) > 0.0 else "-"
		var tris: String = fmt_k(int(rec["tris"])) if rec.has("tris") else "-"
		var notes: String = str(rec.get("notes", "")).replace("|", "/").replace("\n", " ").strip_edges()
		if notes.is_empty():
			notes = "-"
		lines.append("| %d | %s (`%s`) | %s | %s | **%s** | %s | %s | %s | %s | %s |" % [
			i + 1, mname, mid, ver, lod, st, favg, fmin, fms, tris, notes
		])
		rows.append({
			"id": mid,
			"name": mname,
			"asset_version": ver,
			"lod": lod,
			"status": st,
			"fps_avg": float(rec.get("fps_avg", 0.0)),
			"fps_min": float(rec.get("fps_min", 0.0)),
			"frame_ms_avg": float(rec.get("frame_ms_avg", 0.0)),
			"tris": int(rec.get("tris", 0)),
			"meshes": int(rec.get("meshes", 0)),
			"mats": int(rec.get("mats", 0)),
			"double_sided": int(rec.get("ds", 0)),
			"notes": str(rec.get("notes", "")),
		})

	lines.append("")
	lines.append("**Summary:** PASS=%d | FAIL=%d | NOT TESTED=%d | TOTAL=%d" % [pass_c, fail_c, nt_c, models.size()])
	var md_text: String = "\n".join(lines) + "\n"

	var md_ok := false
	var fmd := FileAccess.open(REPORT_MD_PATH, FileAccess.WRITE)
	if fmd != null:
		fmd.store_string(md_text)
		fmd.close()
		md_ok = true

	var json_ok := false
	var fj := FileAccess.open(REPORT_JSON_PATH, FileAccess.WRITE)
	if fj != null:
		fj.store_string(JSON.stringify({"device": dev, "summary": {"pass": pass_c, "fail": fail_c, "not_tested": nt_c}, "results": rows}, "  "))
		fj.close()
		json_ok = true

	return {
		"ok": md_ok and json_ok,
		"md_path": ProjectSettings.globalize_path(REPORT_MD_PATH),
		"json_path": ProjectSettings.globalize_path(REPORT_JSON_PATH),
		"md_text": md_text,
		"pass": pass_c,
		"fail": fail_c,
		"not_tested": nt_c,
	}
