extends RefCounted
class_name ZombieCombat

# Defines the 4 regular zombie archetypes (slow, fast, brute, exploder) + boss,
# handles attack windup/execution, and rate-limits contact hit audio to avoid clipping.

const HIT_SFX_MIN_INTERVAL := 0.075
var _sfx_cooldown: float = 0.0

static func get_archetype(kind: String) -> Dictionary:
	match kind:
		"fast":
			return {
				"hp": 24.0,
				"speed": 5.65,
				"dmg": 4.6,
				"radius": 0.42,
				"mass": 0.78,
				"kb_resist": 0.08,
				"windup": 0.24,
				"atk_cd": 0.85,
				"scale": Vector3(0.95, 1.04, 0.95),
				"color": Color(0.62, 0.26, 0.22),
				"tint": Color(1.0, 0.72, 0.65),
			}
		"brute":
			return {
				"hp": 148.0,
				"speed": 2.85,
				"dmg": 11.5,
				"radius": 0.78,
				"mass": 2.8,
				"kb_resist": 0.72,
				"windup": 0.46,
				"atk_cd": 1.35,
				"scale": Vector3(1.38, 1.28, 1.38),
				"color": Color(0.24, 0.30, 0.28),
				"tint": Color(0.68, 0.86, 0.78),
			}
		"exploder":
			return {
				"hp": 28.0,
				"speed": 3.55,
				"dmg": 16.0,
				"radius": 0.50,
				"mass": 1.0,
				"kb_resist": 0.15,
				"windup": 0.34,
				"atk_cd": 1.20,
				"scale": Vector3(1.16, 0.98, 1.16),
				"color": Color(0.86, 0.52, 0.14),
				"tint": Color(1.0, 0.82, 0.35),
			}
		"boss":
			return {
				"hp": 950.0,
				"speed": 3.50,
				"dmg": 18.0,
				"radius": 1.65,
				"mass": 8.0,
				"kb_resist": 0.94,
				"windup": 0.50,
				"atk_cd": 1.25,
				"scale": Vector3(2.4, 2.4, 2.4),
				"color": Color(0.46, 0.11, 0.13),
				"tint": Color(1.0, 0.35, 0.30),
			}
		_:
			return {
				"hp": 34.0,
				"speed": 2.35,
				"dmg": 3.6,
				"radius": 0.46,
				"mass": 1.0,
				"kb_resist": 0.20,
				"windup": 0.36,
				"atk_cd": 1.08,
				"scale": Vector3(1.0, 1.0, 1.0),
				"color": Color(0.35, 0.46, 0.31),
				"tint": Color(0.95, 1.0, 0.92),
			}

func tick(dt: float) -> void:
	if _sfx_cooldown > 0.0:
		_sfx_cooldown = maxf(0.0, _sfx_cooldown - dt)

func try_play_hit_sfx(audio: Node) -> void:
	if _sfx_cooldown > 0.0 or audio == null:
		return
	if audio.has_method("play_zombie_hit"):
		audio.play_zombie_hit()
		_sfx_cooldown = HIT_SFX_MIN_INTERVAL

func execute_attack(z: Dictionary, tgt_is_soldier: bool, tgt_soldier_idx: int, player: Node, infantry: Node, effects: Node) -> bool:
	var arch := get_archetype(String(z["kind"]))
	z["atk_cd"] = float(arch["atk_cd"])
	if String(z["kind"]) == "exploder":
		# Signal caller to detonate exploder on contact attack
		return true
	if tgt_is_soldier:
		if infantry != null and infantry.has_method("damage_soldier"):
			infantry.damage_soldier(tgt_soldier_idx, float(z["dmg"]) * 1.4, effects)
	else:
		if player != null and player.has_method("take_damage"):
			player.take_damage(float(z["dmg"]))
	return false
