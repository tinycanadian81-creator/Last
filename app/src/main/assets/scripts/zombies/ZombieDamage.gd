extends RefCounted
class_name ZombieDamage

# Handles differentiated hit reactions (PKT, 30mm, 120mm, explosion, ram, exploder chain),
# knockback/stagger physics, hit-flash timing, and kill/ram streak counters.

const CombatCls := preload("res://scripts/zombies/ZombieCombat.gd")
const StateCls := preload("res://scripts/zombies/ZombieStateMachine.gd")

const STREAK_WINDOW := 3.6

var kill_count: int = 0
var ram_kill_count: int = 0
var kill_streak: int = 0
var ram_streak: int = 0
var best_streak: int = 0
var boss_killed: bool = false
var _streak_timer: float = 0.0

func reset() -> void:
	kill_count = 0
	ram_kill_count = 0
	kill_streak = 0
	ram_streak = 0
	best_streak = 0
	boss_killed = false
	_streak_timer = 0.0

func tick(dt: float) -> void:
	if _streak_timer > 0.0:
		_streak_timer = maxf(0.0, _streak_timer - dt)
		if _streak_timer <= 0.0:
			kill_streak = 0
			ram_streak = 0

func apply_damage(
	z: Dictionary,
	dmg: float,
	hit_dir: Vector3,
	damage_kind: String,
	crowd: ZombieCrowdManager,
	combat: ZombieCombat,
	effects: Node,
	audio: Node,
	event_bus: Node
) -> Dictionary:
	if not bool(z.get("alive", false)):
		return {"kills": 0, "detonate_pos": Vector3.ZERO, "should_detonate": false}

	var kind := String(z["kind"])
	var arch := CombatCls.get_archetype(kind)
	var resist := float(arch["kb_resist"])

	# Weapon-specific armor/damage tuning
	var mult := 1.0
	if kind == "brute" and damage_kind == "pkt":
		mult = 0.72
	elif kind == "brute" and damage_kind in ["shell_120mm", "explosion"]:
		mult = 1.25
	var final_dmg := dmg * mult

	var hp_v := float(z["hp"]) - final_dmg
	z["hp"] = hp_v
	z["hit_flash"] = 0.14

	if hp_v <= 0.0:
		var zpos: Vector3 = z["pos"]
		var should_detonate := (kind == "exploder" and not bool(z.get("detonated", false)))
		if should_detonate:
			z["detonated"] = true
		crowd.mark_dead(int(z["idx"]))
		kill_count += 1
		kill_streak += 1
		if damage_kind == "ram":
			ram_kill_count += 1
			ram_streak += 1
		best_streak = maxi(best_streak, kill_streak)
		_streak_timer = STREAK_WINDOW
		if kind == "boss":
			boss_killed = true

		if effects != null:
			var flat := Vector3(hit_dir.x, 0.0, hit_dir.z)
			if flat.length_squared() < 0.001:
				flat = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1))
			flat = flat.normalized()
			var big := damage_kind in ["explosion", "shell_120mm", "ram", "exploder"]
			effects.spawn_blood_burst(zpos, flat, big)
			var launch := flat * (9.0 if damage_kind in ["explosion", "exploder"] else (7.0 if damage_kind == "ram" else (5.0 if damage_kind == "shell_120mm" else 2.2)))
			launch.y = 4.6 if damage_kind in ["explosion", "exploder", "shell_120mm"] else 1.4
			if kind != "boss":
				effects.spawn_corpse(zpos, float(z["yaw"]), int(z.get("appearance", 0)), launch)
			var debris_col := Color(0.95, 0.56, 0.16) if kind == "exploder" else Color(0.45, 0.08, 0.08)
			effects.spawn_debris(zpos + Vector3(0.0, 0.85, 0.0), debris_col, 4 if damage_kind == "ram" else 3)
		combat.try_play_hit_sfx(audio)
		if event_bus != null:
			event_bus.emit_signal("zombie_killed", kind, zpos, damage_kind == "ram")
		return {"kills": 1, "detonate_pos": zpos, "should_detonate": should_detonate}

	# Non-lethal hit reaction: stagger or knockback scaled by weapon & archetype mass
	var kb_power := 0.0
	var stagger_dur := 0.0
	match damage_kind:
		"shell_120mm", "explosion":
			kb_power = 11.5
		"shell_30mm":
			kb_power = 5.4
		"ram":
			kb_power = 13.5
		"exploder":
			kb_power = 9.0
		_:
			stagger_dur = 0.14

	var flat_dir := Vector3(hit_dir.x, 0.0, hit_dir.z)
	if flat_dir.length_squared() < 0.001:
		flat_dir = Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0))
	flat_dir = flat_dir.normalized()

	var eff_kb := kb_power * (1.0 - resist)
	if eff_kb >= 2.2:
		z["kb_vel"] = flat_dir * eff_kb
		StateCls.transition(z, StateCls.STATE_KNOCKBACK, clampf(0.18 + eff_kb * 0.025, 0.18, 0.45))
	elif stagger_dur > 0.0 and resist < 0.85:
		StateCls.transition(z, StateCls.STATE_STAGGER, stagger_dur * (1.0 - resist * 0.6))

	if effects != null and damage_kind != "pkt":
		effects.spawn_debris((z["pos"] as Vector3) + Vector3(0.0, 1.0, 0.0), Color(0.55, 0.10, 0.10), 2)
	combat.try_play_hit_sfx(audio)
	return {"kills": 0, "detonate_pos": Vector3.ZERO, "should_detonate": false}

func handle_ram(z: Dictionary, p_pos: Vector3, p_speed: float, p_radius: float, player: Node, crowd: ZombieCrowdManager, combat: ZombieCombat, effects: Node, audio: Node, event_bus: Node) -> Dictionary:
	var zpos: Vector3 = z["pos"]
	var rdx := zpos.x - p_pos.x
	var rdz := zpos.z - p_pos.z
	var rd2 := rdx * rdx + rdz * rdz
	var reach := float(z["r"]) + p_radius
	if rd2 >= reach * reach:
		return {"collided": false, "killed": false, "pos": zpos, "detonate_pos": Vector3.ZERO, "should_detonate": false}

	var d := maxf(0.01, sqrt(rd2))
	var nx := rdx / d
	var nz := rdz / d
	var kind := String(z["kind"])
	var mass := float(CombatCls.get_archetype(kind)["mass"])
	var ram_threshold := 4.8 + mass * 1.15
	if kind != "boss" and p_speed >= ram_threshold:
		var res := apply_damage(z, 999.0, Vector3(nx, 0.0, nz), "ram", crowd, combat, effects, audio, event_bus)
		if kind == "brute" and player != null and player.has_method("take_damage"):
			player.take_damage(3.5)
		return {
			"collided": true,
			"killed": int(res["kills"]) > 0,
			"pos": zpos,
			"detonate_pos": res["detonate_pos"],
			"should_detonate": bool(res["should_detonate"]),
		}

	# Push away with minor knockback when vehicle moves slowly
	var pushed := Vector3(p_pos.x + nx * reach, 0.0, p_pos.z + nz * reach)
	if p_speed > 2.2 and kind != "boss":
		z["kb_vel"] = Vector3(nx, 0.0, nz) * (p_speed * 1.4 / maxf(0.8, mass))
		StateCls.transition(z, StateCls.STATE_KNOCKBACK, 0.22)
	return {"collided": true, "killed": false, "pos": pushed, "detonate_pos": Vector3.ZERO, "should_detonate": false}
