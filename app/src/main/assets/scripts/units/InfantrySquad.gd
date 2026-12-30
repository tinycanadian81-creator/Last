extends Node3D
class_name InfantrySquad

## Six-man dismount squad using the detailed soldier model from the
## reference base. Soldiers climb out of the rear of the vehicle, run to a
## formation around the hull, walk/run to keep up while it moves, and drop
## to one knee with AKs shouldered when the vehicle stops. Pressing the
## button again sends them running back to the rear doors.

const SQUAD_COUNT := 6

var soldiers: Array[Dictionary] = []
var disembarked: bool = false
var deployment_state: String = "embarked" # embarked | disembarking | deployed | embarking
var alive_count: int = 0
var _revive_cd: float = 0.0

func spawn_squad(start_pos: Vector3) -> void:
	name = "InfantrySquad"
	clear_squad()
	var offsets := [
		Vector3(-3.4, 0.0, -3.0), Vector3(-4.3, 0.0, 0.0), Vector3(-3.4, 0.0, 3.0),
		Vector3(3.4, 0.0, -3.0), Vector3(4.3, 0.0, 0.0), Vector3(3.4, 0.0, 3.0),
	]
	var exit_offsets := [
		Vector3(-0.85, 0.0, 4.7), Vector3(-0.85, 0.0, 5.4), Vector3(-0.85, 0.0, 6.1),
		Vector3(0.85, 0.0, 4.7), Vector3(0.85, 0.0, 5.4), Vector3(0.85, 0.0, 6.1),
	]
	for i in SQUAD_COUNT:
		var visual := SoldierVisual.new()
		visual.name = "InfantrySoldier_" + str(i + 1)
		visual.scale = Vector3.ONE * SoldierVisual.SCALE
		visual.position = start_pos + offsets[i]
		visual.set_pose("guard", true)
		visual.set_rifle_mode("ready")
		add_child(visual)
		soldiers.append({
			"idx": i,
			"alive": true,
			"hp": 72.0,
			"max_hp": 72.0,
			"node": visual,
			"visual": visual,
			"offset": offsets[i],
			"exit_offset": exit_offsets[i],
			"vel": Vector3.ZERO,
			"fire_cd": randf() * 0.2,
			"phase": float(i) * 1.13,
			"pose_mode": "guard",
			"stuck_time": 0.0,
			"detour_timer": 0.0,
		})
	alive_count = SQUAD_COUNT
	disembarked = false
	deployment_state = "embarked"
	visible = false

func clear_squad() -> void:
	for s in soldiers:
		var n := s.get("node", null) as Node3D
		if n != null and is_instance_valid(n):
			n.queue_free()
	soldiers.clear()
	alive_count = 0
	disembarked = false
	deployment_state = "embarked"

func toggle_embark(player_pos: Vector3, hull_yaw: float = 0.0) -> bool:
	if deployment_state in ["embarked", "embarking"]:
		disembarked = true
		deployment_state = "disembarking"
		visible = true
		var basis := Basis(Vector3.UP, hull_yaw)
		for s in soldiers:
			if bool(s["alive"]):
				var visual := s["visual"] as SoldierVisual
				visual.visible = true
				visual.position = player_pos + basis * (s["exit_offset"] as Vector3)
				visual.rotation.y = hull_yaw
				s["vel"] = Vector3.ZERO
		return true
	disembarked = false
	deployment_state = "embarking"
	return false

func get_alive_positions() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if deployment_state == "embarked" or not visible:
		return out
	for s in soldiers:
		if bool(s["alive"]):
			out.append({"idx": int(s["idx"]), "pos": (s["visual"] as SoldierVisual).position})
	return out

func damage_soldier(idx: int, dmg: float, effects: Node) -> void:
	if idx < 0 or idx >= soldiers.size():
		return
	var s: Dictionary = soldiers[idx]
	if not bool(s["alive"]):
		return
	var nhp := float(s["hp"]) - dmg
	s["hp"] = nhp
	if nhp <= 0.0:
		s["alive"] = false
		alive_count = maxi(0, alive_count - 1)
		var visual := s["visual"] as SoldierVisual
		visual.visible = false
		if effects != null:
			effects.spawn_blood(visual.position)
			effects.spawn_debris(visual.position + Vector3(0.0, 0.8, 0.0), Color(0.35, 0.1, 0.1), 4)

func reinforce_from_tigr(drop_pos: Vector3) -> void:
	for s in soldiers:
		s["alive"] = true
		s["hp"] = float(s["max_hp"])
		s["vel"] = Vector3.ZERO
		var visual := s["visual"] as SoldierVisual
		visual.position = drop_pos + (s["offset"] as Vector3) * 0.7
		visual.visible = true
		visual.set_pose("guard")
		visual.set_rifle_mode("ready")
	alive_count = soldiers.size()
	disembarked = true
	deployment_state = "deployed"
	visible = true

func tick(dt: float, t: float, player: Node, zombie_sys: Node, proj_sys: Node, world_physics: Node, effects: Node, audio: Node) -> void:
	if player == null:
		return
	if _revive_cd > 0.0:
		_revive_cd = maxf(0.0, _revive_cd - dt)
	if deployment_state == "embarked" or alive_count <= 0:
		return

	var p_pos: Vector3 = player.position
	var hull_yaw := float(player.get("hull_yaw")) if player.get("hull_yaw") != null else float(player.rotation.y)
	var turret_yaw := float(player.get("turret_yaw")) if player.get("turret_yaw") != null else hull_yaw
	var vehicle_speed := absf(float(player.get("speed"))) if player.get("speed") != null else 0.0
	var vehicle_stopped := vehicle_speed < 0.35
	var hull_basis := Basis(Vector3.UP, hull_yaw)
	var all_arrived := true

	for s in soldiers:
		if not bool(s["alive"]):
			continue
		var visual := s["visual"] as SoldierVisual
		var pos := visual.position
		var slot := p_pos + hull_basis * (s["offset"] as Vector3)
		var exit_slot := p_pos + hull_basis * (s["exit_offset"] as Vector3)
		var target := exit_slot if deployment_state == "embarking" else slot

		var nearest: Dictionary = {}
		if zombie_sys != null and zombie_sys.has_method("find_nearest"):
			nearest = zombie_sys.find_nearest(pos, 27.0)
		var zombie_pos := Vector3.ZERO
		var zombie_dist := 999.0
		if not nearest.is_empty():
			zombie_pos = nearest["pos"]
			zombie_dist = pos.distance_to(zombie_pos)

		# Damped slot: formation points rotate rigidly with the hull,
		# so steering at the raw slot jerked soldiers sideways at the
		# gate/highway turns. Chase a smoothed copy of the slot.
		var slot_smooth: Vector3 = s.get("slot_smooth", target)
		slot_smooth = slot_smooth.lerp(target, 1.0 - exp(-dt * 3.2))
		s["slot_smooth"] = slot_smooth
		var delta := slot_smooth - pos
		delta.y = 0.0
		var dist := delta.length()
		if dist > 0.95:
			all_arrived = false

		var desired_vel := Vector3.ZERO
		if dist > 0.28:
			var cap := clampf(2.4 + dist * 0.78, 3.1, 8.4)
			if vehicle_speed > 3.0 and deployment_state != "embarking":
				cap = maxf(cap, minf(vehicle_speed + 1.6, 8.8))
			desired_vel = (delta / dist) * minf(cap, dist * 2.4)
		# Obstacle detour: if a parked vehicle/building blocks the straight
		# line to the slot, sidestep toward the vehicle centreline for a
		# moment instead of running forever against the collision box.
		var detour_timer := float(s.get("detour_timer", 0.0))
		if detour_timer > 0.0 and desired_vel.length() > 0.1:
			detour_timer = maxf(0.0, detour_timer - dt)
			s["detour_timer"] = detour_timer
			var fwd_dir := desired_vel.normalized()
			var side_sign := -signf(float((s["offset"] as Vector3).x)) if absf(float((s["offset"] as Vector3).x)) > 0.1 else 1.0
			var perp := Vector3(-fwd_dir.z, 0.0, fwd_dir.x) * side_sign
			desired_vel = (fwd_dir * 0.35 + perp * 0.85).normalized() * desired_vel.length()
		if zombie_dist < 2.35 and deployment_state != "embarking":
			var away := pos - zombie_pos
			away.y = 0.0
			if away.length_squared() > 0.001:
				desired_vel = away.normalized() * 5.2

		var vel: Vector3 = s["vel"]
		vel = vel.lerp(desired_vel, 1.0 - exp(-dt * 5.2))
		if desired_vel.length() < 0.05 and vel.length() < 0.22:
			vel = Vector3.ZERO
		s["vel"] = vel
		var np := pos + vel * dt
		np.y = 0.0
		if world_physics != null and world_physics.has_method("resolve_circle"):
			var cres: Dictionary = world_physics.resolve_circle(np, 0.42, 0.0, false)
			np = cres["pos"]
			np.y = 0.0
		visual.position = np
		if desired_vel.length() > 1.0 and (np - pos).length() < desired_vel.length() * dt * 0.35:
			var stuck := float(s.get("stuck_time", 0.0)) + dt
			if stuck > 0.35 and float(s.get("detour_timer", 0.0)) <= 0.0:
				s["detour_timer"] = 1.15
				stuck = 0.0
			s["stuck_time"] = stuck
		else:
			s["stuck_time"] = maxf(0.0, float(s.get("stuck_time", 0.0)) - dt * 2.0)
		var move_speed := vel.length()

		# Pose state: kneel only once the vehicle has stopped and the
		# soldier has reached his slot; otherwise walk or run.
		var pose_mode := "guard"
		if deployment_state == "embarking" or deployment_state == "disembarking":
			pose_mode = "run" if move_speed > 3.2 else ("walk" if move_speed > 0.45 else "guard")
		elif vehicle_stopped and (dist < 0.95 or (dist < 1.8 and float(s.get("stuck_time", 0.0)) > 0.8)) and zombie_dist >= 2.35:
			pose_mode = "guard"
		elif move_speed > 3.35:
			pose_mode = "run"
		elif move_speed > 0.45:
			pose_mode = "walk"
		else:
			pose_mode = "guard"

		if pose_mode != String(s["pose_mode"]):
			s["pose_mode"] = pose_mode
			match pose_mode:
				"kneel":
					visual.set_pose("guard")
					visual.set_rifle_mode("aim")
				"walk", "run":
					visual.set_pose("walk")
					visual.set_rifle_mode("ready")
				_:
					visual.set_pose("guard")
					visual.set_rifle_mode("aim")

		# Facing: movement direction while moving, target while kneeling.
		var face_yaw := visual.rotation.y
		if pose_mode == "kneel" or pose_mode == "guard":
			if not nearest.is_empty():
				var aim_d := zombie_pos - visual.position
				face_yaw = atan2(-aim_d.x, -aim_d.z)
			else:
				face_yaw = turret_yaw
		elif move_speed > 0.45:
			face_yaw = atan2(-vel.x, -vel.z)
		visual.rotation.y = lerp_angle(visual.rotation.y, face_yaw, 1.0 - exp(-dt * 6.0))
		var firing_now := not nearest.is_empty() and pose_mode != "run" and deployment_state != "embarking"
		visual.animate(dt, move_speed, "shoot" if firing_now else pose_mode, float(s["phase"]))

		# Fire from kneeling / standing / walking, not at a full sprint.
		var fcd := float(s["fire_cd"]) - dt
		if not nearest.is_empty() and pose_mode != "run" and deployment_state != "embarking":
			if fcd <= 0.0:
				s["fire_cd"] = 0.17 + randf() * 0.07
				var mp := visual.get_muzzle_global()
				var dir := ((zombie_pos + Vector3(0.0, 0.95, 0.0)) - mp).normalized()
				visual.play_recoil()
				if effects != null:
					effects.spawn_muzzle_flash(mp, dir, 0.46)
					effects.spawn_muzzle_smoke(mp, dir, 0.30)
				if audio != null and audio.has_method("play_mg"):
					audio.play_mg(true)
				if proj_sys != null and proj_sys.has_method("spawn"):
					proj_sys.spawn(mp, dir, 94.0, 13.0, 0.0, "ak74")
			else:
				s["fire_cd"] = fcd
		else:
			s["fire_cd"] = maxf(fcd, 0.0)

	if deployment_state == "disembarking" and all_arrived:
		deployment_state = "deployed"
	elif deployment_state == "embarking" and all_arrived:
		deployment_state = "embarked"
		visible = false
		for s in soldiers:
			s["vel"] = Vector3.ZERO
