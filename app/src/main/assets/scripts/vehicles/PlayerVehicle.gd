extends Node3D
class_name PlayerVehicle

signal fired_main(origin: Vector3, dir: Vector3, speed: float, dmg: float, radius: float, kind: String)
signal fired_mg(origin: Vector3, dir: Vector3, speed: float, dmg: float)
signal ammo_picked_up(amount: int, total: int, max_total: int)
signal ammo_empty()

var vehicle_id: String = "btr80a"
var spec: Dictionary = {}

var hp: float = 135.0
var max_hp: float = 135.0
var armor_mitigation: float = 0.38
var ammo: int = 60
var max_ammo: int = 60
var ammo_cap: int = 90
var _empty_warn_cd: float = 0.0
var speed: float = 0.0
var hull_yaw: float = 0.0
var turret_yaw: float = 0.0
var barrel_pitch: float = 0.0
var steer_angle: float = 0.0
var fire_cooldown: float = 0.0
var mg_cooldown: float = 0.0
var reload_timer: float = 0.0
var repair_cooldown: float = 0.0
var auto_mg_enabled: bool = true

var susp_pitch: float = 0.0
var susp_pitch_vel: float = 0.0
var susp_roll: float = 0.0
var susp_roll_vel: float = 0.0
var susp_heave: float = 0.0
var susp_heave_vel: float = 0.0
var recoil_offset: float = 0.0
var exhaust_timer: float = 0.0
var trail_accum: float = 0.0

var model_refs: Dictionary = {}
var _aim_world: Vector3 = Vector3.ZERO
var _has_aim_world: bool = false
var _reticle_root: Node3D = null
var _reticle_mat: StandardMaterial3D = null
var _sight_line: MeshInstance3D = null
var _reticle_time: float = 0.0
var _headlight: SpotLight3D = null
var _headlight_lenses: Array[MeshInstance3D] = []
var _headlights_enabled: bool = true
var _headlight_factor: float = 0.45

func configure(p_vehicle_id: String, start_pos: Vector3, start_yaw: float = -PI * 0.5) -> void:
	vehicle_id = p_vehicle_id
	for ch in get_children():
		ch.queue_free()

	var prog := get_node_or_null("/root/ProgressionManager")
	if prog != null and prog.has_method("get_modified_vehicle_spec"):
		spec = prog.get_modified_vehicle_spec(vehicle_id)
	else:
		spec = VehicleData.get_spec(vehicle_id)

	if vehicle_id == "abrams":
		model_refs = T72Builder.build()
	elif vehicle_id == "bmp2":
		front_z = -3.10; lamp_x = 1.05; lamp_y = 1.08
	elif vehicle_id == "tigr":
		model_refs = TigrBuilder.build("gun_support")
	elif vehicle_id == "ural":
		model_refs = Ural4320Builder.build()
		_ensure_ural_turret(model_refs)
	else:
		model_refs = Btr80Builder.build()

	add_child(model_refs["root"])
	max_hp = float(spec["max_hp"])
	hp = max_hp
	armor_mitigation = float(spec["armor"])
	max_ammo = int(spec["max_ammo"])
	var extra_res := int(spec.get("reserve_extra", 0))
	ammo_cap = max_ammo + preload("res://scripts/core/GameConfig.gd").AMMO_RESERVE_BONUS + extra_res
	ammo = max_ammo
	position = start_pos
	hull_yaw = start_yaw
	turret_yaw = start_yaw
	rotation.y = hull_yaw
	speed = 0.0
	reload_timer = 0.0
	repair_cooldown = 0.0
	_empty_warn_cd = 0.0
	_setup_headlights()
	_setup_aim_reticle()
	_update_turret_transform()

func _ensure_ural_turret(refs: Dictionary) -> void:
	var bp: Node3D = refs.get("body_pivot", null)
	if bp == null:
		return
	var turret := Node3D.new()
	turret.name = "UralRoofTurret"
	turret.position = Vector3(0.0, 2.38, -0.94)
	bp.add_child(turret)
	var m_dark := StandardMaterial3D.new()
	m_dark.albedo_color = Color(0.14, 0.16, 0.14)
	m_dark.roughness = 0.6
	var m_steel := StandardMaterial3D.new()
	m_steel.albedo_color = Color(0.28, 0.30, 0.28)
	m_steel.metallic = 0.72
	m_steel.roughness = 0.42
	var base_bm := BoxMesh.new(); base_bm.size = Vector3(0.92, 0.22, 0.92)
	var base_mi := MeshInstance3D.new(); base_mi.mesh = base_bm; base_mi.material_override = m_dark
	turret.add_child(base_mi)
	var gun_pivot := Node3D.new()
	gun_pivot.position = Vector3(0.0, 0.24, -0.20)
	turret.add_child(gun_pivot)
	var b_cyl := CylinderMesh.new(); b_cyl.top_radius = 0.055; b_cyl.bottom_radius = 0.07; b_cyl.height = 1.65
	var b_mi := MeshInstance3D.new(); b_mi.mesh = b_cyl; b_mi.material_override = m_steel
	b_mi.rotation_degrees.x = 90.0; b_mi.position = Vector3(0.0, 0.0, -0.82)
	gun_pivot.add_child(b_mi)
	var muzzle := Node3D.new()
	muzzle.position = Vector3(0.0, 0.0, -1.72)
	gun_pivot.add_child(muzzle)
	refs["turret"] = turret
	refs["gun_pivot"] = gun_pivot
	refs["muzzle"] = muzzle
	refs["mg_muzzle"] = muzzle

func _setup_headlights() -> void:
	_headlight_lenses.clear()
	if vehicle_id == "abrams": # T-72: no headlights per owner request
		_headlight = null
		return
	var front_z := -3.05
	var lamp_x := 0.92
	var lamp_y := 1.42
	if vehicle_id == "abrams":
		front_z = -2.52; lamp_x = 0.88; lamp_y = 0.84
	elif vehicle_id == "bmp2":
		model_refs = Bmp2Builder.build()
	elif vehicle_id == "tigr":
		front_z = -2.48; lamp_x = 0.84; lamp_y = 1.14
	elif vehicle_id == "ural":
		front_z = -3.16; lamp_x = 0.96; lamp_y = 1.24

	_headlight = SpotLight3D.new()
	_headlight.name = "VehicleHeadlight"
	_headlight.position = Vector3(0.0, lamp_y + 0.15, front_z - 0.12)
	_headlight.rotation_degrees = Vector3(-13.0, 0.0, 0.0)
	_headlight.light_color = Color(1.0, 0.92, 0.74)
	_headlight.spot_range = 36.0
	_headlight.spot_attenuation = 1.15
	_headlight.spot_angle = 42.0
	_headlight.spot_angle_attenuation = 0.75
	_headlight.shadow_enabled = false
	add_child(_headlight)

	var lens_mat := StandardMaterial3D.new()
	lens_mat.albedo_color = Color(1.0, 0.94, 0.76)
	lens_mat.emission_enabled = true
	lens_mat.emission = Color(1.0, 0.90, 0.65)
	lens_mat.emission_energy_multiplier = 2.6
	lens_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var lens_bm := BoxMesh.new()
	lens_bm.size = Vector3(0.32, 0.16, 0.08)
	for sx in [-lamp_x, lamp_x]:
		var lens := MeshInstance3D.new()
		lens.mesh = lens_bm
		lens.material_override = lens_mat
		lens.position = Vector3(sx, lamp_y, front_z)
		lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(lens)
		_headlight_lenses.append(lens)

	_apply_headlight_state()

func set_headlights_enabled(enabled: bool) -> void:
	_headlights_enabled = enabled
	_apply_headlight_state()

func set_headlight_factor(factor: float) -> void:
	_headlight_factor = maxf(0.0, factor)
	_apply_headlight_state()

func _apply_headlight_state() -> void:
	var active := _headlights_enabled and _headlight_factor > 0.05
	if _headlight != null and is_instance_valid(_headlight):
		_headlight.visible = active
		_headlight.light_energy = 3.2 * _headlight_factor
	for lens in _headlight_lenses:
		if lens != null and is_instance_valid(lens):
			lens.visible = _headlights_enabled

func _setup_aim_reticle() -> void:
	if _reticle_root != null and is_instance_valid(_reticle_root):
		_reticle_root.queue_free()
	_reticle_root = Node3D.new()
	_reticle_root.name = "CannonAimReticle"
	_reticle_root.top_level = true

	_reticle_mat = StandardMaterial3D.new()
	_reticle_mat.albedo_color = Color(1.0, 0.22, 0.16, 0.92)
	_reticle_mat.emission_enabled = true
	_reticle_mat.emission = Color(1.0, 0.18, 0.12)
	_reticle_mat.emission_energy_multiplier = 2.4
	_reticle_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_reticle_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var torus := TorusMesh.new()
	torus.inner_radius = 1.45
	torus.outer_radius = 1.75
	torus.rings = 24
	torus.ring_segments = 10
	var ring_mi := MeshInstance3D.new()
	ring_mi.mesh = torus
	ring_mi.material_override = _reticle_mat
	ring_mi.position.y = 0.18
	ring_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_reticle_root.add_child(ring_mi)

	for arm in [Vector3(1.1, 0.08, 0.14), Vector3(0.14, 0.08, 1.1)]:
		var bm := BoxMesh.new(); bm.size = arm
		var mi := MeshInstance3D.new(); mi.mesh = bm; mi.material_override = _reticle_mat
		mi.position.y = 0.19
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_reticle_root.add_child(mi)

	var dot_m := CylinderMesh.new(); dot_m.top_radius = 0.22; dot_m.bottom_radius = 0.22; dot_m.height = 0.12
	var dot_mi := MeshInstance3D.new(); dot_mi.mesh = dot_m; dot_mi.material_override = _reticle_mat
	dot_mi.position.y = 0.20
	dot_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_reticle_root.add_child(dot_mi)

	var line_bm := BoxMesh.new(); line_bm.size = Vector3(0.08, 0.05, 1.0)
	_sight_line = MeshInstance3D.new()
	_sight_line.mesh = line_bm
	var line_mat := _reticle_mat.duplicate() as StandardMaterial3D
	line_mat.albedo_color = Color(1.0, 0.30, 0.18, 0.42)
	_sight_line.material_override = line_mat
	_sight_line.top_level = true
	_sight_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_reticle_root)
	add_child(_sight_line)

func add_ammo(amount: int) -> void:
	var prog := get_node_or_null("/root/ProgressionManager")
	var bonus_mult := float(prog.get_ammo_pickup_multiplier()) if (prog != null and prog.has_method("get_ammo_pickup_multiplier")) else 1.0
	var scaled_amt := maxi(1, int(round(float(amount) * bonus_mult)))
	var prev := ammo
	ammo = mini(ammo_cap, ammo + scaled_amt)
	var gained := ammo - prev
	ammo_picked_up.emit(gained, ammo, max_ammo)
	var bus := get_node_or_null("/root/EventBus")
	if bus != null:
		bus.emit_signal("ammo_changed", ammo, max_ammo, ammo_cap)

func set_aim_world(world_pt: Vector3) -> void:
	_aim_world = world_pt
	_has_aim_world = true

func try_repair() -> bool:
	if repair_cooldown > 0.0 or hp >= max_hp:
		return false
	var prog := get_node_or_null("/root/ProgressionManager")
	var cd_mult := float(prog.get_repair_cooldown_multiplier()) if (prog != null and prog.has_method("get_repair_cooldown_multiplier")) else 1.0
	hp = minf(max_hp, hp + max_hp * 0.45)
	repair_cooldown = 18.0 * cd_mult
	return true

func take_damage(amount: float) -> void:
	var actual := amount * (1.0 - armor_mitigation)
	hp = maxf(0.0, hp - actual)

func get_hull_radius() -> float:
	return float(spec.get("radius", 2.15))

func get_forward_dir() -> Vector3:
	return Vector3(-sin(hull_yaw), 0.0, -cos(hull_yaw))

func get_seat_world_positions() -> Array[Vector3]:
	var out: Array[Vector3] = []
	var seats: Array = model_refs.get("seats", [])
	for s in seats:
		if is_instance_valid(s):
			out.append((s as Node3D).global_position)
	return out

func tick(dt: float, throttle: float, steer_in: float, turret_delta: float, want_fire: bool, world_physics: Node, zombies: Array, effects: Node, audio: Node, zombie_sys: Node = null) -> void:
	if fire_cooldown > 0.0:
		fire_cooldown = maxf(0.0, fire_cooldown - dt)
	if mg_cooldown > 0.0:
		mg_cooldown = maxf(0.0, mg_cooldown - dt)
	if repair_cooldown > 0.0:
		repair_cooldown = maxf(0.0, repair_cooldown - dt)
	if _empty_warn_cd > 0.0:
		_empty_warn_cd = maxf(0.0, _empty_warn_cd - dt)
	_reticle_time += dt

	var max_fwd: float = spec["max_fwd"]
	var max_rev: float = spec["max_rev"]
	var accel: float = spec["accel"]
	var decel: float = spec["decel"]
	var brake: float = spec["brake"]

	var prev_speed := speed
	if absf(throttle) > 0.05:
		var opposing := (throttle > 0.0 and speed < -0.3) or (throttle < 0.0 and speed > 0.3)
		if opposing:
			speed = move_toward(speed, 0.0, brake * dt)
		elif throttle > 0.0:
			var torque_factor := 0.72 + 0.28 * minf(1.0, absf(speed) / 5.5)
			speed = minf(max_fwd * throttle, speed + accel * torque_factor * absf(throttle) * dt)
		else:
			speed = maxf(-max_rev * absf(throttle), speed - accel * 0.82 * absf(throttle) * dt)
	else:
		speed = move_toward(speed, 0.0, decel * dt)

	var target_steer := -steer_in * 0.36
	steer_angle = move_toward(steer_angle, target_steer, dt * 3.2)
	var turn_auth: float
	if vehicle_id == "abrams":
		turn_auth = 0.85 + 0.15 * minf(1.0, absf(speed) / 6.0)
	else:
		turn_auth = 0.28 + 0.72 * minf(1.0, absf(speed) / 7.5)
	var rev_sign := -1.0 if speed < -0.5 else 1.0
	hull_yaw += -steer_in * float(spec["turn_rate"]) * turn_auth * rev_sign * dt
	hull_yaw = wrapf(hull_yaw, -PI, PI)

	var fwd := get_forward_dir()
	var next_pos := position + fwd * (speed * dt)
	next_pos.y = 0.0
	if world_physics != null and world_physics.has_method("resolve_circle"):
		var col_res: Dictionary = world_physics.resolve_circle(next_pos, get_hull_radius(), absf(speed), true, self, effects, audio, zombie_sys)
		next_pos = col_res["pos"]
		var sm := float(col_res.get("speed_mult", 1.0))
		if sm < 0.999:
			speed *= sm
		elif bool(col_res.get("hit", false)):
			speed *= 0.42
	next_pos = preload("res://scripts/core/GameConfig.gd").clamp_player_pos(next_pos)
	position = next_pos
	rotation.y = hull_yaw

	var long_acc := (speed - prev_speed) / maxf(0.001, dt)
	var lat_acc := speed * (-steer_in) * turn_auth * 1.4
	var target_pitch := clampf(-long_acc * 0.0055, -0.055, 0.055)
	var target_roll := clampf(lat_acc * 0.005, -0.055, 0.055)
	var k := 44.0
	var c := 7.4
	susp_pitch_vel += ((target_pitch - susp_pitch) * k - susp_pitch_vel * c) * dt
	susp_pitch += susp_pitch_vel * dt
	susp_roll_vel += ((target_roll - susp_roll) * k - susp_roll_vel * c) * dt
	susp_roll += susp_roll_vel * dt
	susp_heave_vel += ((-susp_heave) * 56.0 - susp_heave_vel * 9.2) * dt
	susp_heave += susp_heave_vel * dt

	var body_pivot: Node3D = model_refs.get("body_pivot", null)
	if body_pivot != null:
		body_pivot.rotation.x = susp_pitch
		body_pivot.rotation.z = susp_roll
		body_pivot.position.y = susp_heave

	var wheel_roll_delta := -(speed * dt) / 0.56
	if vehicle_id == "abrams" or vehicle_id == "bmp2": # T-72 & BMP-2: scroll track/wheel texture
		for tm in model_refs.get("track_mats", []):
			(tm as StandardMaterial3D).uv1_offset.x += wheel_roll_delta * 0.14
	for w in model_refs.get("wheels", []):
		(w as Node3D).rotation.x += wheel_roll_delta
	for sp in model_refs.get("steer_pivots", []):
		(sp as Node3D).rotation.y = steer_angle

	if absf(turret_delta) > 0.001:
		_has_aim_world = false
		turret_yaw = wrapf(turret_yaw + turret_delta * 2.2 * dt, -PI, PI)
	elif _has_aim_world:
		var t_node: Node3D = model_refs.get("turret", null)
		var base_p := t_node.global_position if t_node != null else position
		var d := _aim_world - base_p
		if Vector2(d.x, d.z).length() > 0.8:
			var desired := atan2(-d.x, -d.z)
			var diff := wrapf(desired - turret_yaw, -PI, PI)
			turret_yaw = wrapf(turret_yaw + clampf(diff, -3.4 * dt, 3.4 * dt), -PI, PI)
			barrel_pitch = clampf(atan2(d.y - 0.6, Vector2(d.x, d.z).length()), -0.14, 0.28)

	if recoil_offset > 0.0:
		recoil_offset = maxf(0.0, recoil_offset - dt * 1.45)
	var br: Node3D = model_refs.get("barrel_recoil", null)
	if br != null:
		if vehicle_id == "abrams":
			br.position.x = -recoil_offset
		else:
			br.position.z = recoil_offset

	_update_turret_transform()

	# Engine exhaust smoke, driven by engine load. The old puffs (0.38 m,
	# 0.48 s life, alpha capped at 0.42 in the pool) were effectively
	# invisible from the 34 m gameplay camera. Load combines throttle,
	# acceleration and speed, so idle wisps stay faint while pulling away
	# or ramming throws a darker, denser plume. Rate is capped by the
	# timer: at most ~2 puffs per 0.055 s, ~35 alive in the shared pool.
	exhaust_timer -= dt
	if exhaust_timer <= 0.0:
		var load := clampf(absf(throttle) * 0.62 + clampf(absf(long_acc) / 6.0, 0.0, 0.5) + clampf(absf(speed) / float(spec.get("max_fwd", 14.0)), 0.0, 1.0) * 0.28, 0.0, 1.0)
		exhaust_timer = lerpf(0.20, 0.055, load)
		if effects != null and effects.has_method("spawn_smoke"):
			var ex_list: Array = model_refs.get("exhausts", [])
			if ex_list.is_empty() and model_refs.has("exhaust") and model_refs["exhaust"] != null:
				ex_list = [model_refs["exhaust"]]
			var puff_size := lerpf(0.75, 1.75, load)
			var puff_ttl := lerpf(0.65, 1.15, load)
			var puff_col := Color(0.42, 0.43, 0.45).lerp(Color(0.12, 0.12, 0.13), load)
			if ex_list.is_empty():
				# Fallback model without exhaust markers: rear hull point.
				var rear := position - fwd * 3.4 + Vector3(0.0, 1.1, 0.0)
				effects.spawn_smoke(rear, -fwd * (2.0 + load * 3.0) + Vector3(0.0, 1.5 + load, 0.0), puff_col, puff_size, puff_ttl, lerpf(0.9, 2.0, load))
			for ex in ex_list:
				var ex_pos := (ex as Node3D).global_position
				var jitter := Vector3(randf_range(-0.06, 0.06), randf_range(0.0, 0.08), randf_range(-0.06, 0.06))
				var back_vel := -fwd * (2.0 + load * 3.2 + absf(speed) * 0.18) + Vector3(0.0, 1.5 + load * 1.1, 0.0)
				effects.spawn_smoke(ex_pos - fwd * 0.2 + jitter, back_vel, puff_col, puff_size, puff_ttl, lerpf(0.9, 2.0, load))

	trail_accum += absf(speed) * dt
	if trail_accum >= 0.48 and effects != null and effects.has_method("spawn_tire_track"):
		trail_accum = 0.0
		var r_dir := Vector3(cos(hull_yaw), 0.0, -sin(hull_yaw))
		var tw: float = float(spec.get("track_width", 1.25))
		effects.spawn_tire_track(position - r_dir * tw - fwd * 1.6, hull_yaw)
		effects.spawn_tire_track(position + r_dir * tw - fwd * 1.6, hull_yaw)

	if want_fire and fire_cooldown <= 0.0:
		if ammo > 0:
			ammo -= 1
			fire_cooldown = float(spec["fire_rate"])
			var is_light := (vehicle_id != "abrams")
			recoil_offset = 0.14 if vehicle_id == "tigr" else (0.22 if is_light else 0.34)
			susp_pitch_vel -= 0.08 if vehicle_id == "tigr" else (0.16 if is_light else 0.28)
			var m_node: Node3D = model_refs.get("muzzle", null)
			var m_pos := m_node.global_position if m_node != null else (position + Vector3(0.0, 2.0, 0.0))
			var fire_dir := Vector3(-sin(turret_yaw), sin(barrel_pitch) * 0.25, -cos(turret_yaw)).normalized()
			if effects != null:
				effects.spawn_muzzle_flash(m_pos, fire_dir, 1.0 if vehicle_id == "tigr" else (1.35 if is_light else 2.2))
				effects.spawn_muzzle_smoke(m_pos, fire_dir, 1.0)
			if audio != null:
				audio.play_cannon(is_light)
			if zombie_sys != null and zombie_sys.has_method("notify_noise"):
				zombie_sys.notify_noise(m_pos, 96.0 if is_light else 120.0, 1.8, "cannon")
			var bus := get_node_or_null("/root/EventBus")
			if bus != null:
				bus.emit_signal("ammo_changed", ammo, max_ammo, ammo_cap)
			fired_main.emit(m_pos, fire_dir, float(spec["shell_speed"]), float(spec["shell_dmg"]), float(spec["blast_r"]), String(spec["shell_kind"]))
		elif _empty_warn_cd <= 0.0:
			_empty_warn_cd = 2.6
			ammo_empty.emit()
			var bus2 := get_node_or_null("/root/EventBus")
			if bus2 != null:
				bus2.emit_signal("ammo_depleted")

	_update_aim_reticle()

	if auto_mg_enabled and mg_cooldown <= 0.0:
		var mg_range: float = float(spec["mg_range"])
		var best_z: Dictionary = {}
		var best_d2 := mg_range * mg_range
		for z in zombies:
			if not z["alive"]:
				continue
			var dz: Vector3 = z["pos"] - position
			var d2 := dz.x * dz.x + dz.z * dz.z
			if d2 < best_d2:
				best_d2 = d2
				best_z = z
		if not best_z.is_empty():
			mg_cooldown = float(spec["mg_rate"])
			var mg_node: Node3D = model_refs.get("mg_muzzle", null)
			var mg_pos := mg_node.global_position if mg_node != null else (position + Vector3(0.0, 1.9, 0.0))
			var target_pt := (best_z["pos"] as Vector3) + Vector3(0.0, 0.95, 0.0)
			var mg_dir := (target_pt - mg_pos).normalized()
			if effects != null:
				effects.spawn_muzzle_flash(mg_pos, mg_dir, 0.58)
				effects.spawn_muzzle_smoke(mg_pos, mg_dir, 0.42)
			if audio != null:
				audio.play_mg(false)
			if zombie_sys != null and zombie_sys.has_method("notify_noise"):
				zombie_sys.notify_noise(mg_pos, 58.0, 1.0, "pkt")
			fired_mg.emit(mg_pos, mg_dir, 96.0, float(spec["mg_dmg"]))

func _update_turret_transform() -> void:
	var t_node: Node3D = model_refs.get("turret", null)
	if t_node != null:
		if vehicle_id == "abrams": # T-72 model space: Z is up
			t_node.rotation.z = wrapf(turret_yaw - hull_yaw, -PI, PI)
		else:
			t_node.rotation.y = wrapf(turret_yaw - hull_yaw, -PI, PI)
	var gp: Node3D = model_refs.get("gun_pivot", null)
	if gp != null:
		if vehicle_id == "abrams":
			gp.rotation.y = barrel_pitch
		else:
			gp.rotation.x = barrel_pitch

func _update_aim_reticle() -> void:
	if _reticle_root == null or not is_instance_valid(_reticle_root):
		return
	var turret_dir := Vector3(-sin(turret_yaw), 0.0, -cos(turret_yaw))
	var aim_dist := 24.0
	if _has_aim_world:
		var flat_d := Vector2(_aim_world.x - position.x, _aim_world.z - position.z).length()
		aim_dist = clampf(flat_d, 6.0, 48.0)
	var target_pt := position + turret_dir * aim_dist
	target_pt.y = 0.0
	_reticle_root.global_position = target_pt
	var pulse := 0.92 + 0.14 * sin(_reticle_time * 6.5)
	_reticle_root.scale = Vector3(pulse, 1.0, pulse)
	if _reticle_mat != null:
		if ammo <= 0:
			_reticle_mat.albedo_color = Color(0.55, 0.58, 0.62, 0.52)
			_reticle_mat.emission = Color(0.35, 0.36, 0.40)
		elif ammo <= 10:
			_reticle_mat.albedo_color = Color(1.0, 0.58, 0.12, 0.95)
			_reticle_mat.emission = Color(1.0, 0.48, 0.08)
		else:
			_reticle_mat.albedo_color = Color(1.0, 0.18, 0.14, 0.94)
			_reticle_mat.emission = Color(1.0, 0.14, 0.10)
	if _sight_line != null and is_instance_valid(_sight_line):
		var m_node: Node3D = model_refs.get("muzzle", null)
		var start_p := m_node.global_position if m_node != null else (position + Vector3(0.0, 1.8, 0.0))
		start_p.y = 0.25
		var end_p := Vector3(target_pt.x, 0.25, target_pt.z)
		var seg := end_p - start_p
		var slen := maxf(0.1, seg.length())
		_sight_line.global_position = (start_p + end_p) * 0.5
		_sight_line.rotation = Vector3(0.0, atan2(-seg.x, -seg.z), 0.0)
		_sight_line.scale = Vector3(1.0, 1.0, slen)
