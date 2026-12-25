extends RefCounted
class_name ZombiePerception

# Evaluates zombie vision, noise stimuli (cannon, explosions, PKT, engine, airstrike),
# and target prioritization (player vs infantry squad vs loudest noise event).

const MAX_NOISE_EVENTS := 12

var _noises: Array[Dictionary] = []

func clear() -> void:
	_noises.clear()

func emit_noise(pos: Vector3, radius: float, strength: float = 1.0, kind: String = "gunshot") -> void:
	var ttl := 6.5 if strength >= 1.5 else 3.8
	# Coalesce nearby recent noises of same kind to prevent buffer churn
	for ev in _noises:
		if String(ev["kind"]) == kind and (ev["pos"] as Vector3).distance_squared_to(pos) < 36.0:
			ev["pos"] = pos
			ev["radius"] = maxf(float(ev["radius"]), radius)
			ev["strength"] = maxf(float(ev["strength"]), strength)
			ev["ttl"] = maxf(float(ev["ttl"]), ttl)
			return
	if _noises.size() >= MAX_NOISE_EVENTS:
		_noises.remove_at(0)
	_noises.append({
		"pos": Vector3(pos.x, 0.0, pos.z),
		"radius": radius,
		"strength": strength,
		"kind": kind,
		"ttl": ttl,
	})

func tick_noises(dt: float) -> void:
	var i := _noises.size() - 1
	while i >= 0:
		var t := float(_noises[i]["ttl"]) - dt
		if t <= 0.0:
			_noises.remove_at(i)
		else:
			_noises[i]["ttl"] = t
		i -= 1

func evaluate(z: Dictionary, p_pos: Vector3, p_speed: float, soldier_list: Array) -> Dictionary:
	var pos: Vector3 = z["pos"]
	var dx_p := p_pos.x - pos.x
	var dz_p := p_pos.z - pos.z
	var d2_p := dx_p * dx_p + dz_p * dz_p

	var is_horde := String(z["zone"]) == "horde" or String(z["kind"]) == "boss"
	var sight_r := 130.0 if is_horde else (72.0 if p_speed > 5.5 else 54.0)
	if String(z["kind"]) == "fast":
		sight_r += 10.0
	var sight_r2 := sight_r * sight_r

	var sees_target := (d2_p <= sight_r2)
	var tgt_pos := p_pos if sees_target else Vector3.ZERO
	var tgt_d2 := d2_p
	var tgt_is_soldier := false
	var tgt_soldier_idx := -1

	for s in soldier_list:
		var sp: Vector3 = s["pos"]
		var sd2 := (sp.x - pos.x) * (sp.x - pos.x) + (sp.z - pos.z) * (sp.z - pos.z)
		if sd2 < tgt_d2 and sd2 < 960.0:
			tgt_d2 = sd2
			tgt_pos = sp
			tgt_is_soldier = true
			tgt_soldier_idx = int(s["idx"])
			sees_target = true

	var hears_noise := false
	var noise_pos := Vector3.ZERO
	if not sees_target and not _noises.is_empty():
		var best_score := 0.0
		for ev in _noises:
			var np: Vector3 = ev["pos"]
			var nr := float(ev["radius"])
			var nd2 := (np.x - pos.x) * (np.x - pos.x) + (np.z - pos.z) * (np.z - pos.z)
			if nd2 <= nr * nr:
				var score := float(ev["strength"]) * (1.0 - sqrt(nd2) / maxf(1.0, nr))
				if score > best_score:
					best_score = score
					noise_pos = np
					hears_noise = true

	return {
		"sees_target": sees_target,
		"tgt_pos": tgt_pos,
		"tgt_d2": tgt_d2,
		"tgt_is_soldier": tgt_is_soldier,
		"tgt_soldier_idx": tgt_soldier_idx,
		"hears_noise": hears_noise,
		"noise_pos": noise_pos,
		"is_horde": is_horde,
	}
