extends Node3D
class_name ZombieSystem

# Facade & coordinator for the 7 modular Zombie AI systems:
#   ZombieCrowdManager, ZombiePerception, ZombieNavigation, ZombieStateMachine,
#   ZombieCombat, ZombieDamage, ZombieAnimation.
# Preserves full API compatibility with GameMain, MissionController, ProjectileSystem,
# InfantrySquad, TigrSupportUnit, Mi24Helicopter, PlayerVehicle, and WorldPhysicsManager.

const Cfg := preload("res://scripts/core/GameConfig.gd")
const CrowdCls := preload("res://scripts/zombies/ZombieCrowdManager.gd")
const PercepCls := preload("res://scripts/zombies/ZombiePerception.gd")
const NavCls := preload("res://scripts/zombies/ZombieNavigation.gd")
const StateCls := preload("res://scripts/zombies/ZombieStateMachine.gd")
const CombatCls := preload("res://scripts/zombies/ZombieCombat.gd")
const DmgCls := preload("res://scripts/zombies/ZombieDamage.gd")
const AnimCls := preload("res://scripts/zombies/ZombieAnimation.gd")

const MAX_ZOMBIES := Cfg.MAX_ZOMBIES
const ANIM_POOL_SIZE := Cfg.DEFAULT_ANIM_POOL_SIZE

var zombies: Array[Dictionary] = []
var active_count: int = 0
var kill_count: int = 0
var ram_kill_count: int = 0
var kill_streak: int = 0
var ram_streak: int = 0
var boss_killed: bool = false

var _crowd: ZombieCrowdManager = CrowdCls.new()
var _perception: ZombiePerception = PercepCls.new()
var _nav: ZombieNavigation = NavCls.new()
var _combat: ZombieCombat = CombatCls.new()
var _damage: ZombieDamage = DmgCls.new()
var _anim: ZombieAnimation = AnimCls.new()

var _mmis: Array[MultiMeshInstance3D] = []
var _hide_xf := Transform3D(Basis().scaled(Vector3(0.0001, 0.0001, 0.0001)), Vector3(0.0, -100.0, 0.0))
var _diag_logged_tier0_first: bool = false
var _last_effects: Node = null
var _last_t: float = 0.0
var _groan_timer: float = 1.0

func _ready() -> void:
	_crowd.init_pool(MAX_ZOMBIES)
	zombies = _crowd.zombies

	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.86
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED # baked LOD winding is mirrored
	mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_OPAQUE_ONLY
	mat.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
	mat.no_depth_test = false

	# Mid LOD: 12 baked low-poly pack models (~750 tris) in MultiMeshes,
	# one per variant, so distant zombies are real models, not silhouettes.
	for variant in AnimCls.PACK_FILES.size():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		var lod_scene: PackedScene = load("res://models/zombies/lod_%d.glb" % variant)
		var lod_inst: Node3D = lod_scene.instantiate()
		var lod_mi := lod_inst.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		mm.mesh = lod_mi.mesh
		if variant == 0 and mm.mesh != null:
			var arrs := mm.mesh.surface_get_arrays(0)
			print("[ZombieLOD] lod_0 has_vertex_color=", (arrs.size() > Mesh.ARRAY_COLOR and arrs[Mesh.ARRAY_COLOR] != null), " surfs=", mm.mesh.get_surface_count())
		lod_inst.free()
		mm.instance_count = MAX_ZOMBIES
		mm.visible_instance_count = 0
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF # blob+tier0 shadows only: horde shadow pass was a heater
		mmi.custom_aabb = AABB(Vector3(-1550.0, -5.0, -250.0), Vector3(1800.0, 20.0, 500.0))
		add_child(mmi)
		_mmis.append(mmi)
		_anim.lod_mms.append(mm)

	_anim.init_pool(self, ANIM_POOL_SIZE)

	var bus := get_node_or_null("/root/EventBus")
	if bus != null and bus.has_signal("building_collapsed") and not bus.is_connected("building_collapsed", _on_building_collapsed):
		bus.connect("building_collapsed", _on_building_collapsed)

func _on_building_collapsed(_building_id: int, _center: Vector3) -> void:
	_nav.invalidate()

func set_anim_pool_limit(limit: int) -> void:
	_anim.set_pool_limit(limit)
	var released := _anim.release_excess_slots(zombies, _last_effects)
	_anim.begin_lod_frame()
	for zi in released:
		if zi >= 0 and zi < zombies.size() and bool(zombies[zi]["alive"]) and String(zombies[zi]["kind"]) != "boss":
			_anim.update_multimesh_instance(zombies[zi], _last_t)
	_anim.end_lod_frame()

func invalidate_navigation() -> void:
	_nav.invalidate()

func notify_noise(pos: Vector3, radius: float, strength: float = 1.0, kind: String = "gunshot") -> void:
	_perception.emit_noise(pos, radius, strength, kind)

func clear_all() -> void:
	_crowd.clear_all()
	_perception.clear()
	_nav.invalidate()
	_damage.reset()
	_anim.clear_boss(_last_effects)
	_diag_logged_tier0_first = false
	_last_t = 0.0
	_sync_stats()
	for mmi in _mmis:
		mmi.multimesh.visible_instance_count = 0

func spawn_zombie(pos: Vector3, kind: String = "slow", zone: String = "city") -> int:
	var idx := _crowd.alloc_and_spawn(pos, kind, zone)
	if idx >= 0:
		if kind == "boss":
			_anim.ensure_boss_visual(self, pos)
		_sync_stats()
	return idx

func populate_initial_world(physics: Node) -> void:
	clear_all()
	# Highway pickets
	for i in 90:
		var x := -1360.0 + float(i) * 11.0 + randf_range(-3.0, 3.0)
		var z := randf_range(-12.0, 12.0)
		spawn_zombie(Vector3(x, 0.0, z), _crowd.pick_spawn_kind(i, i > 4), "highway")

	# Stary Sobor village zombies
	for i in 42:
		spawn_zombie(Vector3(randf_range(-740.0, -660.0), 0.0, randf_range(-118.0, -40.0)), _crowd.pick_spawn_kind(i, true), "highway")
	# Mashgorodok initial zombies, denser around Medeo/prospekt
	for i in 130:
		var x := randf_range(-345.0, -215.0)
		var z := randf_range(-34.0, 34.0)
		if physics != null and physics.is_point_blocked(x, z, 0.7):
			x = clampf(x, -340.0, -220.0)
			z = randf_range(-9.0, 9.0)
		spawn_zombie(Vector3(x, 0.0, z), _crowd.pick_spawn_kind(i, true), "village")

	# Miass Avtozavod district garrison (~1020 zombies across the real
	# prospekt Avtozavodtsev blocks, DK square and Predzavodskaya square)
	var spawned := 0
	var attempts := 0
	while spawned < 1020 and attempts < 4600:
		attempts += 1
		var x := randf_range(-138.0, 140.0)
		var z := randf_range(-105.0, 95.0)
		if physics != null and physics.is_point_blocked(x, z, 0.7):
			continue
		spawn_zombie(Vector3(x, 0.0, z), _crowd.pick_spawn_kind(spawned, true), "city")
		spawned += 1

func spawn_village_wave(count: int, center: Vector3, physics: Node) -> int:
	var added := 0
	for i in count:
		var ang := (float(i) / float(maxi(1, count))) * TAU + randf_range(-0.2, 0.2)
		var dist := randf_range(26.0, 52.0)
		var p := Vector3(center.x + cos(ang) * dist, 0.0, clampf(center.z + sin(ang) * dist, -44.0, 44.0))
		if physics != null and physics.is_point_blocked(p.x, p.z, 0.6):
			p.z = clampf(center.z + sin(ang) * 9.0, -8.5, 8.5)
		if spawn_zombie(p, _crowd.pick_spawn_kind(i, true), "village") >= 0:
			added += 1
	print("[DIAG][M2] spawn_village_wave req=%d added=%d active=%d max=%d" % [count, added, active_count, MAX_ZOMBIES])
	return added

func spawn_city_horde(count: int, center: Vector3, physics: Node) -> int:
	var added := 0
	# Horde converges on the DK plaza outpost from the district streets.
	var anchors := [
		Vector3(40, 0, -60), Vector3(88, 0, -72), Vector3(130, 0, -42),
		Vector3(28, 0, 0), Vector3(134, 0, 0),
		Vector3(40, 0, 58), Vector3(88, 0, 66), Vector3(128, 0, 48),
	]
	for i in count:
		var a: Vector3 = anchors[i % anchors.size()]
		var off := Vector3(randf_range(-10.0, 10.0), 0.0, randf_range(-10.0, 10.0))
		var p := Vector3(clampf(a.x + off.x, -140.0, 142.0), 0.0, clampf(a.z + off.z, -108.0, 98.0))
		if p.distance_to(center) < 18.0:
			p = a
		if physics != null and physics.is_point_blocked(p.x, p.z, 0.6):
			p = a
		if spawn_zombie(p, _crowd.pick_spawn_kind(i, true), "horde") >= 0:
			added += 1
	return added

func spawn_boss(pos: Vector3) -> int:
	return spawn_zombie(pos, "boss", "boss")

func count_in_radius(center: Vector3, radius: float) -> int:
	return _crowd.count_in_radius(center, radius)

func count_zone(zone_name: String) -> int:
	return _crowd.count_zone(zone_name)

func has_alive_boss() -> bool:
	return _crowd.has_alive_boss()

func find_nearest(pos: Vector3, max_range: float) -> Dictionary:
	return _crowd.find_nearest(pos, max_range)

func find_first_hit(p0: Vector3, p1: Vector3, hit_radius: float) -> Dictionary:
	return _crowd.find_first_hit(p0, p1, hit_radius)

func damage_zombie(z: Dictionary, dmg: float, effects: Node, audio: Node, by_ram: bool = false, hit_dir: Vector3 = Vector3.ZERO, damage_kind: String = "") -> int:
	var eff_kind := damage_kind if damage_kind != "" else ("ram" if by_ram else "pkt")
	var bus := get_node_or_null("/root/EventBus")
	var res := _damage.apply_damage(z, dmg, hit_dir, eff_kind, _crowd, _combat, effects, audio, bus)
	var kills := int(res["kills"])
	if kills > 0:
		_anim.hide_lod_instance(z)
		if String(z["kind"]) == "boss":
			_anim.remove_boss_visual(effects)
		if bool(res["should_detonate"]):
			kills += _trigger_exploder_blast(res["detonate_pos"], effects, audio)
		_sync_stats()
	return kills

func apply_splash(center: Vector3, radius: float, max_dmg: float, effects: Node, audio: Node, damage_kind: String = "explosion") -> int:
	var kills := 0
	var r2 := radius * radius
	var local_ids: Array[int] = []
	_crowd.grid.query_radius(center.x, center.z, radius, local_ids)
	for zi in local_ids:
		var z: Dictionary = zombies[zi]
		if not bool(z["alive"]):
			continue
		var p: Vector3 = z["pos"]
		var dx := p.x - center.x
		var dz := p.z - center.z
		var d2 := dx * dx + dz * dz
		if d2 <= r2:
			var dist := sqrt(d2)
			var falloff := clampf(1.0 - (dist / maxf(0.1, radius)) * 0.65, 0.25, 1.0)
			var hit_dir := Vector3(dx, 0.0, dz)
			kills += damage_zombie(z, max_dmg * falloff, effects, audio, false, hit_dir, damage_kind)
	return kills

func _trigger_exploder_blast(pos: Vector3, effects: Node, audio: Node) -> int:
	if effects != null and effects.has_method("spawn_explosion"):
		effects.spawn_explosion(pos + Vector3(0.0, 0.6, 0.0), 4.2)
	if audio != null and audio.has_method("play_explosion"):
		audio.play_explosion(false)
	notify_noise(pos, 72.0, 1.6, "explosion")
	return apply_splash(pos, 5.2, 68.0, effects, audio, "exploder")

func _sync_stats() -> void:
	active_count = _crowd.active_count
	kill_count = _damage.kill_count
	ram_kill_count = _damage.ram_kill_count
	kill_streak = _damage.kill_streak
	ram_streak = _damage.ram_streak
	boss_killed = _damage.boss_killed

var _dust_timer: float = 0.0
var _director_timer: float = 4.0
func tick(dt: float, t: float, player: Node, infantry: Node, world_physics: Node, effects: Node, audio: Node) -> void:
	# Spawn director (Zombie Driver logic): budget of active zombies,
	# reinforcements run out of buildings around the player.
	_director_timer -= dt
	if _director_timer <= 0.0 and player != null:
		_director_timer = 5.0
		var near_active := 0
		for z in zombies:
			if bool(z.get("alive", false)) and (z["pos"] as Vector3).distance_squared_to(player.position) < 8100.0:
				near_active += 1
		if near_active < 400:
			for i in 20: # spawner_zombie_limit=20 like Zombie Driver
				var ang := randf() * TAU
				var dist := randf_range(48.0, 72.0)
				var sp: Vector3 = player.position + Vector3(cos(ang) * dist, 0, sin(ang) * dist)
				# Keep spawns at least 200m east of the base.
				if sp.x < -1200.0:
					sp.x = -1200.0 + randf_range(0.0, 40.0)
				spawn_zombie(sp, "runner" if i % 4 == 0 else "slow", "city")
	# Crowd dust: shuffling horde raises dust around the player squad.
	_dust_timer -= dt
	if _dust_timer <= 0.0 and effects != null and player != null:
		_dust_timer = 0.30
		var near := 0
		for z in zombies:
			if bool(z.get("alive", false)) and (z["pos"] as Vector3).distance_squared_to(player.position) < 3600.0:
				near += 1
				if near % 24 == 0:
					effects.spawn_dust((z["pos"] as Vector3) + Vector3(randf_range(-1, 1), 0.3, randf_range(-1, 1)), Vector3(randf_range(-0.4, 0.4), 0.5, randf_range(-0.4, 0.4)), 1.25)
		if near > 60:
			_dust_timer = 0.18
	if player == null:
		return
	_last_effects = effects
	_last_t = t
	var p_pos: Vector3 = player.position
	var p_speed: float = absf(float(player.speed))
	var p_radius: float = float(player.get_hull_radius()) if player.has_method("get_hull_radius") else 2.15
	var bus := get_node_or_null("/root/EventBus")

	# Ambient groans from a random nearby zombie (voice-capped in AudioManager)
	_groan_timer -= dt
	if _groan_timer <= 0.0:
		_groan_timer = randf_range(0.9, 2.4)
		if audio != null and audio.has_method("play_zombie_at") and not zombies.is_empty():
			for attempt in 8:
				var rz: Dictionary = zombies[randi() % zombies.size()]
				if bool(rz.get("alive", false)):
					var rp: Vector3 = rz["pos"]
					if rp.distance_squared_to(p_pos) < 3600.0:
						audio.play_zombie_at("groan", rp)
						break
	_combat.tick(dt)
	_damage.tick(dt)
	_perception.tick_noises(dt)
	_nav.update_field(dt, p_pos, world_physics)
	var slice := _crowd.advance_slice(1)

	# Engine noise stimulus when player is accelerating / driving fast
	if p_speed > 4.5:
		notify_noise(p_pos, 32.0 + p_speed * 2.1, 0.85, "engine")

	var soldier_list: Array = []
	var alive_soldier_mask: int = 0
	if infantry != null and infantry.has_method("get_alive_positions"):
		soldier_list = infantry.get_alive_positions()
		for s_entry in soldier_list:
			var s_id := int(s_entry["idx"])
			if s_id >= 0 and s_id < 63:
				alive_soldier_mask |= (1 << s_id)

	var nearby: Array[Dictionary] = []
	_anim.begin_lod_frame()

	for i in MAX_ZOMBIES:
		var z: Dictionary = zombies[i]
		if not bool(z["alive"]):
			continue

		var pos: Vector3 = z["pos"]
		var dx_p := p_pos.x - pos.x
		var dz_p := p_pos.z - pos.z
		var d2_p := dx_p * dx_p + dz_p * dz_p

		# Tier 2 far LOD: freeze distant non-horde zombies beyond 160m
		var is_horde := String(z["zone"]) == "horde" or String(z["kind"]) == "boss"
		if d2_p > 25600.0 and not is_horde:
			if bool(z["sees_target"]) or bool(z["tgt_is_soldier"]):
				z["sees_target"] = false
				z["tgt_is_soldier"] = false
				z["tgt_soldier_idx"] = -1
			continue

		if float(z["hit_flash"]) > 0.0:
			z["hit_flash"] = maxf(0.0, float(z["hit_flash"]) - dt)
		if float(z["atk_cd"]) > 0.0:
			z["atk_cd"] = maxf(0.0, float(z["atk_cd"]) - dt)

		var arch := CombatCls.get_archetype(String(z["kind"]))

		# Time-sliced perception for mid-range crowds
		var had_soldier_tgt := bool(z["tgt_is_soldier"])
		var prev_soldier_idx := int(z["tgt_soldier_idx"])
		var perc: Dictionary
		if _crowd.should_eval_perception(i, d2_p, slice):
			perc = _perception.evaluate(z, p_pos, p_speed, soldier_list)
			var eval_sees := bool(perc["sees_target"])
			z["sees_target"] = eval_sees
			if eval_sees:
				z["tgt_pos"] = perc["tgt_pos"]
				z["tgt_is_soldier"] = perc["tgt_is_soldier"]
				z["tgt_soldier_idx"] = perc["tgt_soldier_idx"]
			else:
				z["tgt_is_soldier"] = false
				z["tgt_soldier_idx"] = -1
		else:
			if had_soldier_tgt:
				var s_alive := (prev_soldier_idx >= 0 and prev_soldier_idx < 63 and (alive_soldier_mask & (1 << prev_soldier_idx)) != 0)
				if not s_alive:
					z["tgt_is_soldier"] = false
					z["tgt_soldier_idx"] = -1
					z["sees_target"] = false
			var tp: Vector3 = z["tgt_pos"]
			var td2 := (tp.x - pos.x) * (tp.x - pos.x) + (tp.z - pos.z) * (tp.z - pos.z)
			perc = {
				"sees_target": bool(z.get("sees_target", false)),
				"tgt_pos": tp,
				"tgt_d2": td2,
				"tgt_is_soldier": bool(z["tgt_is_soldier"]),
				"tgt_soldier_idx": int(z["tgt_soldier_idx"]),
				"hears_noise": false,
				"noise_pos": Vector3.ZERO,
				"is_horde": is_horde,
			}
		if had_soldier_tgt and int(z["state"]) == StateCls.STATE_ATTACK:
			var tgt_soldier_dead := (prev_soldier_idx < 0 or (prev_soldier_idx < 63 and (alive_soldier_mask & (1 << prev_soldier_idx)) == 0))
			if tgt_soldier_dead:
				StateCls.transition(z, StateCls.STATE_WANDER, 1.0)

		var reach := float(z["r"]) + p_radius
		var atk_r := reach + 0.72
		var in_atk_range := (not bool(perc["tgt_is_soldier"]) and d2_p <= atk_r * atk_r) or (bool(perc["tgt_is_soldier"]) and float(perc["tgt_d2"]) <= 2.2)

		var sm := StateCls.step(z, dt, perc, in_atk_range, float(arch["windup"]))
		if bool(sm["attack_release"]):
			if audio != null and audio.has_method("play_zombie_at") and randf() < 0.30:
				audio.play_zombie_at("scream" if randf() < 0.6 else "screech", pos)
			var expl_detonate := _combat.execute_attack(z, bool(z["tgt_is_soldier"]), int(z["tgt_soldier_idx"]), player, infantry, effects)
			if expl_detonate:
				if damage_zombie(z, 999.0, effects, audio, false, Vector3.ZERO, "exploder") > 0:
					continue

		# Compute movement velocity (knockback overrides AI steering)
		var next_pos := pos
		var kb_vel: Vector3 = z["kb_vel"]
		if kb_vel.length_squared() > 0.04:
			next_pos += kb_vel * dt
			z["kb_vel"] = kb_vel.move_toward(Vector3.ZERO, 24.0 * dt)
		else:
			var move_dir := Vector3.ZERO
			var mmode := String(sm["move_mode"])
			if mmode == "chase" or mmode == "investigate":
				var goal_pos: Vector3 = z["tgt_pos"]
				if mmode == "chase" and not bool(z["tgt_is_soldier"]) and d2_p < 196.0:
					# Spread around the hull instead of queueing at one point:
					# each zombie owns a slot angle around the vehicle.
					var slot_a := float(z["phase"]) * 2.399963
					goal_pos = p_pos + Vector3(cos(slot_a), 0.0, sin(slot_a)) * (p_radius + 0.55)
				move_dir = _nav.sample_flow_dir(pos, goal_pos, bool(sm["use_flow"]) and d2_p >= 196.0)
			elif mmode == "wander":
				var wand := t * 0.55 + float(z["phase"])
				move_dir = Vector3(cos(wand), 0.0, sin(wand))
			if d2_p < 2025.0 and move_dir.length_squared() > 0.001:
				var sep := _nav.compute_separation(z, zombies, _crowd.grid)
				move_dir = (move_dir + sep * 0.95).normalized()
			if move_dir.length_squared() > 0.001:
				var tgt_yaw := atan2(-move_dir.x, -move_dir.z)
				z["yaw"] = lerp_angle(float(z["yaw"]), tgt_yaw, clampf(dt * 9.0, 0.0, 1.0))
				var lunge := 1.0
				if mmode == "chase" and d2_p > 6.0 and d2_p < 20.0:
					lunge = 1.45 # final lunge onto the vehicle
				next_pos += move_dir * (float(z["speed"]) * float(sm["speed_mult"]) * lunge * dt)
		next_pos.y = 0.0

		var zr := float(z["r"])
		if world_physics != null and d2_p < 3600.0:
			var col_r: Dictionary = world_physics.resolve_circle(next_pos, zr, 0.0, false)
			next_pos = col_r["pos"]
		next_pos.x = clampf(next_pos.x, Cfg.MAP_MIN_X + zr, Cfg.MAP_MAX_X - zr)
		next_pos.z = clampf(next_pos.z, Cfg.MAP_MIN_Z + zr, Cfg.MAP_MAX_Z - zr)

		var pre_ram_pos := next_pos
		z["pos"] = next_pos

		# Player vehicle ramming / collision scaled by archetype mass
		var ram_res := _damage.handle_ram(z, p_pos, p_speed, p_radius, player, _crowd, _combat, effects, audio, bus)
		if bool(ram_res["killed"]):
			_anim.hide_lod_instance(z)
			if bool(ram_res["should_detonate"]):
				_trigger_exploder_blast(ram_res["detonate_pos"], effects, audio)
			continue
		if bool(ram_res["collided"]):
			var raw_pushed: Vector3 = ram_res["pos"]
			raw_pushed.y = 0.0
			var push_delta := raw_pushed - pre_ram_pos
			push_delta.y = 0.0
			var push_dist := push_delta.length()
			if world_physics != null and push_dist > 0.0001:
				var max_step := maxf(0.25, zr * 1.25)
				var steps := clampi(int(ceil(push_dist / max_step)), 1, 4)
				var step_vec := push_delta * (1.0 / float(steps))
				var cur_p := pre_ram_pos
				for _st in steps:
					var target_p := cur_p + step_vec
					var post_col: Dictionary = world_physics.resolve_circle(target_p, zr, 0.0, false)
					cur_p = post_col["pos"]
					cur_p.y = 0.0
					if bool(post_col.get("hit", false)):
						var bn := cur_p - target_p
						bn.y = 0.0
						var bl2 := bn.length_squared()
						if bl2 > 0.0001:
							bn /= sqrt(bl2)
							var z_kb: Vector3 = z["kb_vel"]
							var into_wall := z_kb.dot(bn)
							if into_wall < 0.0:
								z["kb_vel"] = z_kb - bn * into_wall
				next_pos = cur_p
			else:
				next_pos = raw_pushed
			var pre_cx := next_pos.x
			var pre_cz := next_pos.z
			next_pos.x = clampf(next_pos.x, Cfg.MAP_MIN_X + zr, Cfg.MAP_MAX_X - zr)
			next_pos.z = clampf(next_pos.z, Cfg.MAP_MIN_Z + zr, Cfg.MAP_MAX_Z - zr)
			if next_pos.x != pre_cx or next_pos.z != pre_cz:
				var z_kb_b: Vector3 = z["kb_vel"]
				if (next_pos.x < pre_cx and z_kb_b.x > 0.0) or (next_pos.x > pre_cx and z_kb_b.x < 0.0):
					z_kb_b.x = 0.0
				if (next_pos.z < pre_cz and z_kb_b.z > 0.0) or (next_pos.z > pre_cz and z_kb_b.z < 0.0):
					z_kb_b.z = 0.0
				z["kb_vel"] = z_kb_b
				if world_physics != null:
					var clamped_col: Dictionary = world_physics.resolve_circle(next_pos, zr, 0.0, false)
					var clamped_p: Vector3 = clamped_col["pos"]
					clamped_p.y = 0.0
					next_pos.x = clampf(clamped_p.x, Cfg.MAP_MIN_X + zr, Cfg.MAP_MAX_X - zr)
					next_pos.z = clampf(clamped_p.z, Cfg.MAP_MIN_Z + zr, Cfg.MAP_MAX_Z - zr)
		else:
			next_pos = ram_res["pos"]
		z["pos"] = next_pos
		_crowd.grid.insert_point(i, next_pos.x, next_pos.z)

		if String(z["kind"]) == "boss":
			_anim.hide_lod_instance(z)
			_anim.update_boss(z, t, effects)
		else:
			if d2_p < AnimCls.EXIT_DIST2:
				nearby.append({"d2": d2_p, "z": z, "idx": i})
			if not bool(z["in_tier0"]) and d2_p < 14400.0:
				_anim.update_multimesh_instance(z, t)

	if not _diag_logged_tier0_first and nearby.size() > 0:
		_diag_logged_tier0_first = true
		print("[DIAG][M2] first_tier0_activation nearby=%d pool_limit=%d active=%d" % [nearby.size(), int(_anim.pool_limit), active_count])
	_anim.update_tier0_pool(zombies, nearby, p_pos, effects, t)
	_anim.end_lod_frame()
	_sync_stats()
