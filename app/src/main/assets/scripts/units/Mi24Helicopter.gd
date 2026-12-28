extends Node3D
class_name Mi24Helicopter

## Flyable support helicopter using the detailed Mi-24 from the reference
## base GLB. The static copy inside the base model is hidden; this node
## clones the same body / main-rotor / tail-rotor meshes (shared resources),
## parks on the model's own helipad, spools up, flies to the player's
## position, orbits and works the horde over with the nose machine gun in
## bursts, then returns and lands back on the pad.

signal strike_completed()

var active: bool = false
var model_root: Node3D

var _phase: String = "parked" # parked -> spool -> flying -> strike -> rtb -> landing
var _timer: float = 0.0
var _target_pos: Vector3 = Vector3.ZERO
var _parked_pos: Vector3 = MilitaryBaseModel.PARKED_HELI_POS
var _parked_yaw: float = MilitaryBaseModel.PARKED_HELI_YAW
var _main_rotor_pivot: Node3D
var _tail_rotor_pivot: Node3D
var _main_rotor_base: Basis = Basis.IDENTITY
var _tail_rotor_base: Basis = Basis.IDENTITY
var _main_blur: MeshInstance3D
var _tail_blur: MeshInstance3D
var _gun_marker: Node3D
var _rotor_angle: float = 0.0
var _tail_angle: float = 0.0
var _spool: float = 0.12
var _gun_cd: float = 0.0
var _burst_left: float = 0.0
var _burst_pause: float = 0.0
var _orbit_angle: float = 0.0

func _ready() -> void:
	name = "Mi24Helicopter"
	_build_model()
	scale = Vector3(MilitaryBaseModel.MODEL_SCALE, MilitaryBaseModel.MODEL_SCALE, MilitaryBaseModel.MODEL_SCALE)
	position = _parked_pos
	rotation = Vector3(0.0, _parked_yaw, 0.0)

func _build_model() -> void:
	model_root = Node3D.new()
	model_root.name = "Mi24Model"
	# GLB fuselage runs along +X (nose +X, tail -X); rotate it to the game's
	# forward = -Z convention.
	model_root.rotation.y = PI * 0.5
	add_child(model_root)

	var body := MilitaryBaseModel.duplicate_reference_node("Mi24")
	if body != null:
		body.transform = Transform3D.IDENTITY
		_configure_meshes(body)
		model_root.add_child(body)

	var body_xf := MilitaryBaseModel.reference_node_transform("Mi24")
	_main_rotor_pivot = _add_rotor("Mi24_Rotor", body_xf)
	_tail_rotor_pivot = _add_rotor("Mi24_TailRotor", body_xf)
	if _main_rotor_pivot != null:
		_main_rotor_base = _main_rotor_pivot.transform.basis
		_main_blur = _make_blur_disc(6.05, _main_rotor_pivot.position + Vector3(0.0, 0.04, 0.0), false)
	if _tail_rotor_pivot != null:
		_tail_rotor_base = _tail_rotor_pivot.transform.basis
		_tail_blur = _make_blur_disc(1.55, _tail_rotor_pivot.position, true)

	_gun_marker = Node3D.new()
	_gun_marker.name = "NoseGun"
	_gun_marker.position = Vector3(0.0, 1.05, -7.35)
	add_child(_gun_marker)

func _add_rotor(node_name: String, body_xf: Transform3D) -> Node3D:
	var mesh_node := MilitaryBaseModel.duplicate_reference_node(node_name)
	if mesh_node == null:
		return null
	var pivot := Node3D.new()
	pivot.name = node_name + "Pivot"
	pivot.transform = body_xf.affine_inverse() * MilitaryBaseModel.reference_node_transform(node_name)
	model_root.add_child(pivot)
	mesh_node.transform = Transform3D.IDENTITY
	_configure_meshes(mesh_node)
	pivot.add_child(mesh_node)
	return pivot

func _make_blur_disc(radius: float, pos: Vector3, tail: bool) -> MeshInstance3D:
	var disc_mesh := CylinderMesh.new()
	disc_mesh.top_radius = radius
	disc_mesh.bottom_radius = radius
	disc_mesh.height = 0.035
	disc_mesh.radial_segments = 40
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.08, 0.09, 0.09, 0.0)
	mat.roughness = 0.9
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var disc := MeshInstance3D.new()
	disc.mesh = disc_mesh
	disc.material_override = mat
	disc.position = pos
	if tail:
		disc.rotation_degrees.x = 90.0
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	model_root.add_child(disc)
	return disc

func _configure_meshes(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		mi.visibility_range_end = 320.0
		mi.visibility_range_end_margin = 30.0
		mi.extra_cull_margin = 8.0
	for child in node.get_children():
		_configure_meshes(child)

func set_parked_pos(pos: Vector3) -> void:
	_parked_pos = pos
	if _phase == "parked" and not active:
		position = pos

func get_gun_global() -> Vector3:
	return _gun_marker.global_position if _gun_marker != null else global_position

func call_airstrike(target: Vector3) -> bool:
	if active:
		return false
	active = true
	_phase = "spool"
	_timer = 0.0
	_target_pos = target
	_gun_cd = 0.0
	_burst_left = 0.0
	_burst_pause = 0.25
	return true

func tick(dt: float, zombie_sys: Node, proj_sys: Node, effects: Node, audio: Node) -> void:
	_timer += dt
	var spool_target := 0.12 if _phase == "parked" else 1.0
	_spool = move_toward(_spool, spool_target, dt * (0.85 if _phase != "parked" else 0.35))
	_rotor_angle = wrapf(_rotor_angle + dt * lerpf(2.2, 27.0, _spool), 0.0, TAU)
	_tail_angle = wrapf(_tail_angle + dt * lerpf(3.5, 42.0, _spool), 0.0, TAU)
	if _main_rotor_pivot != null:
		_main_rotor_pivot.transform.basis = _main_rotor_base * Basis(Vector3.UP, _rotor_angle)
	if _tail_rotor_pivot != null:
		_tail_rotor_pivot.transform.basis = _tail_rotor_base * Basis(Vector3.BACK, _tail_angle)
	_update_blur()

	match _phase:
		"parked":
			position = _parked_pos
			rotation = Vector3(0.0, _parked_yaw, 0.0)
		"spool":
			# Rotor wash and a short vertical lift before translating.
			var lift := clampf((_timer - 0.55) / 0.9, 0.0, 1.0)
			position = _parked_pos + Vector3(0.0, lift * lift * 9.0, 0.0)
			rotation.x = lerpf(rotation.x, -0.04, clampf(dt * 2.0, 0.0, 1.0))
			if _timer >= 1.45:
				_phase = "flying"
				_timer = 0.0
		"flying":
			var wp := _target_pos + Vector3(-20.0, 19.0, -24.0)
			if _fly_toward(wp, 37.0, dt, -0.15, 0.05) < 6.0:
				_phase = "strike"
				_timer = 0.0
				_orbit_angle = atan2(position.z - _target_pos.z, position.x - _target_pos.x)
		"strike":
			_orbit_angle += dt * 0.52
			var orbit := _target_pos + Vector3(cos(_orbit_angle) * 29.0, 18.5 + sin(_timer * 0.7) * 1.1, sin(_orbit_angle) * 29.0)
			position = position.lerp(orbit, clampf(dt * 1.9, 0.0, 1.0))
			var look_d := (_target_pos - position).normalized()
			rotation.y = lerp_angle(rotation.y, atan2(-look_d.x, -look_d.z), clampf(dt * 2.6, 0.0, 1.0))
			rotation.x = lerpf(rotation.x, -0.05, clampf(dt * 2.0, 0.0, 1.0))
			rotation.z = lerpf(rotation.z, 0.24, clampf(dt * 2.0, 0.0, 1.0))
			_fire_machine_gun(dt, zombie_sys, proj_sys, effects, audio)
			if _timer >= 12.0:
				_phase = "rtb"
				_timer = 0.0
				strike_completed.emit()
		"rtb":
			var wp := _parked_pos + Vector3(0.0, 15.0, 0.0)
			if _fly_toward(wp, 34.0, dt, -0.12, 0.0) < 4.0:
				_phase = "landing"
				_timer = 0.0
		"landing":
			position = position.lerp(_parked_pos, clampf(dt * 1.15, 0.0, 1.0))
			rotation.y = lerp_angle(rotation.y, _parked_yaw, clampf(dt * 1.8, 0.0, 1.0))
			rotation.x = lerpf(rotation.x, 0.0, clampf(dt * 2.0, 0.0, 1.0))
			rotation.z = lerpf(rotation.z, 0.0, clampf(dt * 2.0, 0.0, 1.0))
			if position.distance_to(_parked_pos) < 0.35:
				position = _parked_pos
				rotation = Vector3(0.0, _parked_yaw, 0.0)
				_phase = "parked"
				_timer = 0.0
				active = false

func _fly_toward(wp: Vector3, speed: float, dt: float, pitch: float, bank: float) -> float:
	var delta := wp - position
	var dist := delta.length()
	if dist > 0.001:
		var dir := delta / dist
		position += dir * minf(dist, speed * dt)
		var flat := Vector3(dir.x, 0.0, dir.z)
		if flat.length_squared() > 0.001:
			rotation.y = lerp_angle(rotation.y, atan2(-flat.x, -flat.z), clampf(dt * 2.4, 0.0, 1.0))
	rotation.x = lerpf(rotation.x, pitch, clampf(dt * 2.0, 0.0, 1.0))
	rotation.z = lerpf(rotation.z, bank, clampf(dt * 2.0, 0.0, 1.0))
	return dist

func _fire_machine_gun(dt: float, zombie_sys: Node, proj_sys: Node, effects: Node, audio: Node) -> void:
	_gun_cd -= dt
	if _burst_pause > 0.0:
		_burst_pause -= dt
		return
	if _burst_left <= 0.0:
		_burst_left = 0.95
	_burst_left -= dt
	if _burst_left <= 0.0:
		_burst_pause = 0.45
		return
	if _gun_cd > 0.0 or zombie_sys == null or proj_sys == null:
		return
	var tgt: Dictionary = zombie_sys.find_nearest(_target_pos, 58.0)
	if tgt.is_empty():
		return
	_gun_cd = 0.072
	var zp: Vector3 = (tgt["pos"] as Vector3) + Vector3(0.0, 0.85, 0.0)
	var mp := get_gun_global()
	# Small dispersion: a nose gun on a moving helicopter is not a laser.
	zp += Vector3(randf_range(-0.55, 0.55), randf_range(-0.15, 0.25), randf_range(-0.55, 0.55))
	var gdir := (zp - mp).normalized()
	proj_sys.spawn(mp, gdir, 112.0, 36.0, 0.0, "mi24_gun")
	if effects != null:
		effects.spawn_muzzle_flash(mp, gdir, 1.15)
		effects.spawn_muzzle_smoke(mp, gdir, 0.55)
	if audio != null and audio.has_method("play_mg"):
		audio.play_mg(false)

func _update_blur() -> void:
	var alpha := clampf((_spool - 0.35) / 0.65, 0.0, 1.0) * 0.13
	for disc in [_main_blur, _tail_blur]:
		if disc != null:
			var mat := disc.material_override as StandardMaterial3D
			if mat != null:
				mat.albedo_color.a = alpha
			disc.visible = alpha > 0.01
