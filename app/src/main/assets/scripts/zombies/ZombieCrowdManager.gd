extends RefCounted
class_name ZombieCrowdManager

# Manages zombie slot pool, SpatialHashGrid synchronization, time-sliced AI scheduling,
# and zone/horde spawning budgets.

const GridCls := preload("res://scripts/core/SpatialHashGrid.gd")
const Cfg := preload("res://scripts/core/GameConfig.gd")
const CombatCls := preload("res://scripts/zombies/ZombieCombat.gd")
const StateCls := preload("res://scripts/zombies/ZombieStateMachine.gd")

var zombies: Array[Dictionary] = []
var grid: SpatialHashGrid = GridCls.new(Cfg.ZOMBIE_CELL_SIZE)
var active_count: int = 0
var _spawn_cursor: int = 0
var _slice_offset: int = 0

func init_pool(max_zombies: int) -> void:
	zombies.clear()
	grid.clear()
	active_count = 0
	_spawn_cursor = 0
	_slice_offset = 0
	for i in max_zombies:
		zombies.append({
			"idx": i,
			"alive": false,
			"pos": Vector3.ZERO,
			"vel": Vector3.ZERO,
			"kb_vel": Vector3.ZERO,
			"yaw": 0.0,
			"hp": 0.0,
			"max_hp": 1.0,
			"speed": 2.0,
			"dmg": 4.0,
			"r": 0.46,
			"atk_cd": 0.0,
			"state": StateCls.STATE_IDLE,
			"state_timer": 0.0,
			"windup_done": false,
			"hit_flash": 0.0,
			"detonated": false,
			"kind": "slow",
			"zone": "city",
			"col": Color(0.38, 0.48, 0.34),
			"phase": randf() * TAU,
			"ai_dir": Vector3.ZERO,
			"tgt_pos": Vector3.ZERO,
			"tgt_is_soldier": false,
			"tgt_soldier_idx": -1,
			"anim_intent": "idle",
			"appearance": 0,
			"in_tier0": false,
			"sees_target": false,
		})

func clear_all() -> void:
	active_count = 0
	_spawn_cursor = 0
	_slice_offset = 0
	grid.clear()
	for z in zombies:
		z["alive"] = false
		z["in_tier0"] = false
		z["sees_target"] = false
		z["detonated"] = false
		z["state"] = StateCls.STATE_IDLE

func advance_slice(steps: int = 1) -> int:
	_slice_offset = (_slice_offset + steps) % 3
	return _slice_offset

func should_eval_perception(idx: int, d2_player: float, slice_offset: int) -> bool:
	# Close zombies evaluate every frame; mid-range zombies time-slice across 3 frames.
	if d2_player < 676.0: # < 26m
		return true
	return (idx % 3) == slice_offset

func alloc_and_spawn(pos: Vector3, kind: String, zone: String) -> int:
	var n := zombies.size()
	if n == 0:
		return -1
	for k in n:
		var idx := (_spawn_cursor + k) % n
		var z: Dictionary = zombies[idx]
		if not bool(z["alive"]):
			_spawn_cursor = (idx + 1) % n
			var arch := CombatCls.get_archetype(kind)
			z["alive"] = true
			z["pos"] = Vector3(pos.x, 0.0, pos.z)
			z["vel"] = Vector3.ZERO
			z["kb_vel"] = Vector3.ZERO
			z["yaw"] = randf() * TAU
			z["hp"] = float(arch["hp"])
			z["max_hp"] = float(arch["hp"])
			z["speed"] = float(arch["speed"]) + randf_range(-0.22, 0.30)
			z["dmg"] = float(arch["dmg"])
			z["r"] = float(arch["radius"])
			z["atk_cd"] = randf() * 0.35
			z["state"] = StateCls.STATE_WANDER
			z["state_timer"] = randf_range(0.8, 2.6)
			z["windup_done"] = false
			z["hit_flash"] = 0.0
			z["detonated"] = false
			z["kind"] = kind
			z["zone"] = zone
			z["appearance"] = randi() % 12
			# Types by appearance: police tougher, spetsnaz armored.
			var app_i := int(z["appearance"])
			var hp_mult := 1.0
			if app_i == 3:
				hp_mult = 1.7
			elif app_i == 4:
				hp_mult = 2.6
			elif app_i == 10:
				hp_mult = 4.5
			elif app_i == 11:
				hp_mult = 7.0
			z["hp"] = float(z["hp"]) * hp_mult
			z["max_hp"] = float(z["max_hp"]) * hp_mult
			var tints := [Color(0.92, 1.0, 0.95), Color(0.95, 0.92, 1.02), Color(0.88, 0.96, 0.90), Color(0.45, 0.55, 0.85), Color(0.30, 0.35, 0.45), Color(0.75, 0.70, 0.65), Color(1.02, 0.85, 0.90), Color(0.80, 0.72, 0.85), Color(0.65, 0.80, 1.05), Color(1.10, 0.75, 0.45), Color(0.45, 0.60, 0.45), Color(0.28, 0.32, 0.30)] # pack variant colours for far crowd
			z["col"] = (arch["color"] as Color).lerp(tints[int(z["appearance"])], 0.55)
			z["phase"] = randf() * TAU
			z["ai_dir"] = Vector3.ZERO
			z["tgt_pos"] = pos
			z["tgt_is_soldier"] = false
			z["tgt_soldier_idx"] = -1
			z["anim_intent"] = "idle"
			z["in_tier0"] = false
			z["sees_target"] = false
			grid.insert_point(idx, pos.x, pos.z)
			active_count += 1
			return idx
	return -1

func mark_dead(idx: int) -> void:
	if idx < 0 or idx >= zombies.size():
		return
	var z: Dictionary = zombies[idx]
	if bool(z["alive"]):
		z["alive"] = false
		z["state"] = StateCls.STATE_DEAD
		z["in_tier0"] = false
		z["sees_target"] = false
		active_count = maxi(0, active_count - 1)
		grid.remove(idx)

func count_in_radius(center: Vector3, radius: float) -> int:
	var r2 := radius * radius
	var cnt := 0
	var local_ids: Array[int] = []
	grid.query_radius(center.x, center.z, radius, local_ids)
	for zi in local_ids:
		var z: Dictionary = zombies[zi]
		if not bool(z["alive"]):
			continue
		var p: Vector3 = z["pos"]
		var dx := p.x - center.x
		var dz := p.z - center.z
		if dx * dx + dz * dz <= r2:
			cnt += 1
	return cnt

func count_zone(zone_name: String) -> int:
	var cnt := 0
	for z in zombies:
		if bool(z["alive"]) and String(z["zone"]) == zone_name:
			cnt += 1
	return cnt

func has_alive_boss() -> bool:
	for z in zombies:
		if bool(z["alive"]) and String(z["kind"]) == "boss":
			return true
	return false

func find_nearest(pos: Vector3, max_range: float) -> Dictionary:
	var best: Dictionary = {}
	var best_d2 := max_range * max_range
	var local_ids: Array[int] = []
	grid.query_radius(pos.x, pos.z, max_range, local_ids)
	for zi in local_ids:
		var z: Dictionary = zombies[zi]
		if not bool(z["alive"]):
			continue
		var p: Vector3 = z["pos"]
		var dx := p.x - pos.x
		var dz := p.z - pos.z
		var d2 := dx * dx + dz * dz
		if d2 < best_d2:
			best_d2 = d2
			best = z
	return best

func find_first_hit(p0: Vector3, p1: Vector3, hit_radius: float) -> Dictionary:
	var seg := p1 - p0
	var seg_len2 := maxf(0.0001, seg.length_squared())
	var local_ids: Array[int] = []
	grid.query_segment(p0, p1, hit_radius + 1.8, local_ids)
	for zi in local_ids:
		var z: Dictionary = zombies[zi]
		if not bool(z["alive"]):
			continue
		var h_off := 2.0 if String(z["kind"]) == "boss" else 0.95
		var zp: Vector3 = (z["pos"] as Vector3) + Vector3(0.0, h_off, 0.0)
		var t := clampf((zp - p0).dot(seg) / seg_len2, 0.0, 1.0)
		var closest := p0 + seg * t
		var rr := hit_radius + float(z["r"])
		if closest.distance_squared_to(zp) <= rr * rr:
			return z
	return {}

func pick_spawn_kind(i: int, allow_specials: bool = true) -> String:
	if not allow_specials:
		return "fast" if (i % 4 == 0) else "slow"
	var m := i % 16
	if m == 15:
		return "brute"
	if m == 11:
		return "exploder"
	if (i % 4) == 0:
		return "fast"
	return "slow"
