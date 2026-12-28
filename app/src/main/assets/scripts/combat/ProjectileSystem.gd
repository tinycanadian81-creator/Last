extends Node3D
class_name ProjectileSystem

const MAX_PROJ := 120

var _mmi: MultiMeshInstance3D
var _projs: Array[Dictionary] = []
var _hide_xf := Transform3D(Basis().scaled(Vector3(0.0001, 0.0001, 0.0001)), Vector3(0, -100, 0))

func _ready() -> void:
	var bm := BoxMesh.new()
	bm.size = Vector3(0.11, 0.11, 2.9) # long RESTAND-style tracer streak
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.78, 0.25)
	mat.emission_energy_multiplier = 3.4

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = bm
	mm.instance_count = MAX_PROJ
	for i in MAX_PROJ:
		mm.set_instance_transform(i, _hide_xf)
		_projs.append({"alive": false})

	_mmi = MultiMeshInstance3D.new()
	_mmi.multimesh = mm
	_mmi.material_override = mat
	_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mmi)

func spawn(origin: Vector3, dir: Vector3, speed: float, dmg: float, splash_r: float, kind: String) -> void:
	for i in MAX_PROJ:
		if not _projs[i]["alive"]:
			var col := Color(1.0, 0.92, 0.55) if kind.begins_with("shell") else Color(1.0, 0.78, 0.35)
			_projs[i] = {
				"alive": true, "pos": origin, "vel": dir.normalized() * speed,
				"dir": dir.normalized(), "dmg": dmg, "splash_r": splash_r,
				"kind": kind, "life": 1.6, "col": col
			}
			return

var _voxel_hit_pos := Vector3.ZERO
func _voxel_segment_hit(voxel_sys: Node, a: Vector3, b: Vector3) -> bool:
	var steps := maxi(1, int(a.distance_to(b) / 1.2))
	for s_i in range(1, steps + 1):
		var pt := a.lerp(b, float(s_i) / float(steps))
		if voxel_sys.hit_test_point(pt):
			_voxel_hit_pos = pt
			return true
	return false

func tick(dt: float, zombie_sys: Node, voxel_sys: Node, effects: Node, audio: Node, world_physics: Node = null) -> int:
	var kills := 0
	var mm := _mmi.multimesh
	for i in MAX_PROJ:
		var p: Dictionary = _projs[i]
		if not p["alive"]:
			continue
		p["life"] = float(p["life"]) - dt
		if float(p["life"]) <= 0.0:
			p["alive"] = false
			mm.set_instance_transform(i, _hide_xf)
			continue

		var prev_pos: Vector3 = p["pos"]
		var next_pos: Vector3 = prev_pos + (p["vel"] as Vector3) * dt
		if String(p["kind"]).begins_with("shell"):
			var v: Vector3 = p["vel"]
			v.y -= 9.8 * dt
			p["vel"] = v
		p["pos"] = next_pos

		var hit := false
		var hit_pos := next_pos
		var static_hit: Dictionary = {}
		if world_physics != null and world_physics.has_method("hit_static_segment"):
			static_hit = world_physics.hit_static_segment(prev_pos, next_pos, 0.35 if String(p["kind"]).begins_with("shell") else 0.12)
		if next_pos.y <= 0.15:
			hit = true
			hit_pos.y = 0.2
		elif voxel_sys != null and _voxel_segment_hit(voxel_sys, prev_pos, next_pos):
			hit = true
			hit_pos = _voxel_hit_pos
		elif bool(static_hit.get("hit", false)):
			# Static walls/buildings (incl. the reference base perimeter):
			# projectiles no longer fly through them to hit zombies behind.
			hit = true
			hit_pos = static_hit["pos"]
		elif world_physics != null and world_physics.has_method("hit_destructible_segment") and world_physics.hit_destructible_segment(prev_pos, next_pos, 0.85 if String(p["kind"]).begins_with("shell") else 0.55, float(p["dmg"]), effects, audio, zombie_sys):
			hit = true
		elif zombie_sys != null:
			var hz: Dictionary = zombie_sys.find_first_hit(prev_pos, next_pos, 1.05 if String(p["kind"]).begins_with("shell") else 0.72)
			if not hz.is_empty():
				hit = true
				hit_pos = hz["pos"] + Vector3(0, 0.9, 0)
				if float(p["splash_r"]) <= 0.1:
					kills += zombie_sys.damage_zombie(hz, float(p["dmg"]), effects, audio, false, p["dir"], String(p["kind"]))

		if hit:
			p["alive"] = false
			mm.set_instance_transform(i, _hide_xf)
			var sr := float(p["splash_r"])
			if sr > 0.1:
				if effects != null:
					effects.spawn_explosion(hit_pos, sr)
				if audio != null:
					audio.play_explosion(sr > 3.5)
				if voxel_sys != null:
					voxel_sys.carve_crater(hit_pos, maxf(sr * 1.9, 3.2), effects) # cannon shells tear whole voxel chunks out
				if zombie_sys != null:
					if zombie_sys.has_method("notify_noise"):
						zombie_sys.notify_noise(hit_pos, 110.0 if sr > 3.5 else 82.0, 2.0, "explosion")
					kills += zombie_sys.apply_splash(hit_pos, sr, float(p["dmg"]), effects, audio, String(p["kind"]))
				if world_physics != null and world_physics.has_method("apply_explosion"):
					world_physics.apply_explosion(hit_pos, sr, float(p["dmg"]), effects, audio, zombie_sys)
			continue

		var yaw := atan2(-(p["dir"] as Vector3).x, -(p["dir"] as Vector3).z)
		var sc := Vector3(1.5, 1.5, 1.6) if String(p["kind"]).begins_with("shell") else Vector3(0.55, 0.55, 0.95)
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, yaw).scaled(sc), next_pos))
		mm.set_instance_color(i, p["col"])

	return kills
