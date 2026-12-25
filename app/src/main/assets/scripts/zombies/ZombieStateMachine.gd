extends RefCounted
class_name ZombieStateMachine

# Finite state machine for zombie behavior and animation intent.

const STATE_IDLE := 0
const STATE_WANDER := 1
const STATE_ALERT := 2
const STATE_INVESTIGATE := 3
const STATE_CHASE := 4
const STATE_ATTACK := 5
const STATE_STAGGER := 6
const STATE_KNOCKBACK := 7
const STATE_DEAD := 8

static func transition(z: Dictionary, next_state: int, duration: float = 0.0) -> void:
	z["state"] = next_state
	z["state_timer"] = duration
	if next_state == STATE_ATTACK:
		z["windup_done"] = false

static func step(z: Dictionary, dt: float, perc: Dictionary, in_attack_range: bool, atk_windup_sec: float) -> Dictionary:
	var st := int(z["state"])
	var timer := float(z["state_timer"]) - dt
	z["state_timer"] = timer

	var sees := bool(perc["sees_target"])
	var hears := bool(perc["hears_noise"])
	var speed_mult := 1.0
	var use_flow := false
	var should_deal_attack := false
	var move_mode := "none" # none | wander | investigate | chase
	var anim := "idle"

	if st == STATE_DEAD:
		return {"speed_mult": 0.0, "use_flow": false, "attack_release": false, "move_mode": "none", "anim": "idle"}

	if st == STATE_KNOCKBACK:
		if timer <= 0.0:
			transition(z, STATE_CHASE if sees else STATE_ALERT, 0.35)
		return {"speed_mult": 0.0, "use_flow": false, "attack_release": false, "move_mode": "none", "anim": "hit"}

	if st == STATE_STAGGER:
		if timer <= 0.0:
			transition(z, STATE_CHASE if sees else STATE_WANDER, 1.2)
		return {"speed_mult": 0.12, "use_flow": false, "attack_release": false, "move_mode": "none", "anim": "hit"}

	if st == STATE_ATTACK:
		if not bool(z["windup_done"]) and timer <= 0.0:
			z["windup_done"] = true
			should_deal_attack = true
			z["state_timer"] = 0.24 # recovery
		elif bool(z["windup_done"]) and timer <= 0.0:
			transition(z, STATE_CHASE if sees else STATE_WANDER, 1.0)
		return {"speed_mult": 0.0, "use_flow": false, "attack_release": should_deal_attack, "move_mode": "none", "anim": "attack"}

	# Non-locked states react immediately to attack range, vision, and noise
	if in_attack_range and float(z["atk_cd"]) <= 0.0 and sees:
		transition(z, STATE_ATTACK, atk_windup_sec)
		return {"speed_mult": 0.0, "use_flow": false, "attack_release": false, "move_mode": "none", "anim": "attack"}

	match st:
		STATE_IDLE:
			if sees:
				transition(z, STATE_ALERT, 0.22)
			elif hears:
				transition(z, STATE_INVESTIGATE, 4.5)
				z["tgt_pos"] = perc["noise_pos"]
			elif timer <= 0.0:
				transition(z, STATE_WANDER, randf_range(1.6, 3.6))
			anim = "idle"
		STATE_WANDER:
			if sees:
				transition(z, STATE_ALERT, 0.20)
			elif hears:
				transition(z, STATE_INVESTIGATE, 4.8)
				z["tgt_pos"] = perc["noise_pos"]
			move_mode = "wander"
			speed_mult = 0.36
			anim = "walk"
		STATE_ALERT:
			if timer <= 0.0:
				transition(z, STATE_CHASE if sees else STATE_INVESTIGATE, 4.0)
			anim = "idle"
		STATE_INVESTIGATE:
			if sees:
				transition(z, STATE_CHASE, 0.0)
			elif hears:
				z["tgt_pos"] = perc["noise_pos"]
				z["state_timer"] = maxf(timer, 3.5)
			elif timer <= 0.0 or (z["pos"] as Vector3).distance_squared_to(z["tgt_pos"] as Vector3) < 9.0:
				transition(z, STATE_WANDER, randf_range(1.5, 3.0))
			move_mode = "investigate"
			speed_mult = 0.72
			use_flow = false
			anim = "walk"
		STATE_CHASE:
			if not sees:
				if hears:
					transition(z, STATE_INVESTIGATE, 4.5)
					z["tgt_pos"] = perc["noise_pos"]
					move_mode = "investigate"
					speed_mult = 0.72
					use_flow = false
					anim = "walk"
				else:
					transition(z, STATE_WANDER, randf_range(1.5, 3.2))
					move_mode = "wander"
					speed_mult = 0.36
					use_flow = false
					anim = "walk"
			else:
				move_mode = "chase"
				speed_mult = 1.0
				use_flow = not bool(perc["tgt_is_soldier"])
				anim = "run" if String(z["kind"]) in ["fast", "boss", "exploder"] else "walk"
				if float(perc.get("tgt_d2", 9999.0)) < 130.0:
					anim = "reach" # arms out, grabbing at the vehicle

	z["anim_intent"] = anim
	return {
		"speed_mult": speed_mult,
		"use_flow": use_flow,
		"attack_release": should_deal_attack,
		"move_mode": move_mode,
		"anim": anim,
	}
