extends Node3D
class_name Mi8Helicopter

signal strike_completed()

var active: bool = false
var _phase: String = "parked" # parked -> flying -> strike -> rtb
var _timer: float = 0.0
var _target_pos: Vector3 = Vector3.ZERO
var _parked_pos: Vector3 = Vector3(-482.5, 0.0, 21.5)
var _main_rotor: Node3D
var _tail_rotor: Node3D
var _gun_cd: float = 0.0
var _rocket_cd: float = 0.0

func _ready() -> void:
	_build_model()
	scale = Vector3(0.78, 0.78, 0.78)
	position = _parked_pos
	rotation.y = -PI * 0.5

func _build_model() -> void:
	var mat_camo := ProceduralTextures.make_material("ural_camo", Color(0.84, 0.86, 0.80), 0.78, 0.12)
	var mat_belly := StandardMaterial3D.new(); mat_belly.albedo_color = Color(0.32, 0.40, 0.46); mat_belly.roughness = 0.74
	var mat_dark := StandardMaterial3D.new(); mat_dark.albedo_color = Color(0.12, 0.13, 0.14); mat_dark.roughness = 0.55; mat_dark.metallic = 0.4
	var mat_glass := StandardMaterial3D.new(); mat_glass.albedo_color = Color(0.08, 0.16, 0.22); mat_glass.roughness = 0.14; mat_glass.metallic = 0.35
	var mat_star := ProceduralTextures.make_material("heli_star", Color.WHITE, 0.68)
	var mat_steel := StandardMaterial3D.new(); mat_steel.albedo_color = Color(0.38, 0.40, 0.42); mat_steel.roughness = 0.48; mat_steel.metallic = 0.55

	# Rounded tapered Mi-8 fuselage (capsule rotated horizontally along Z)
	var fuse_m := CapsuleMesh.new()
	fuse_m.radius = 1.18
	fuse_m.height = 7.4
	fuse_m.radial_segments = 16
	fuse_m.rings = 6
	var fuse := MeshInstance3D.new()
	fuse.mesh = fuse_m
	fuse.material_override = mat_camo
	fuse.rotation_degrees.x = 90.0
	fuse.position = Vector3(0.0, 1.85, 0.0)
	fuse.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(fuse)

	# Light blue-gray underside fairing
	var belly_m := CapsuleMesh.new()
	belly_m.radius = 0.96
	belly_m.height = 6.2
	var belly := MeshInstance3D.new()
	belly.mesh = belly_m
	belly.material_override = mat_belly
	belly.rotation_degrees.x = 90.0
	belly.scale = Vector3(1.0, 1.0, 0.46)
	belly.position = Vector3(0.0, 0.96, 0.0)
	belly.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(belly)

	# Rounded glazed cockpit canopy
	var nose_m := SphereMesh.new()
	nose_m.radius = 1.02
	nose_m.height = 1.85
	nose_m.radial_segments = 14
	var nose := MeshInstance3D.new()
	nose.mesh = nose_m
	nose.material_override = mat_glass
	nose.position = Vector3(0.0, 1.72, -3.25)
	nose.scale = Vector3(0.95, 0.85, 1.15)
	add_child(nose)

	# Twin TV3-117 turbine nacelles + exhausts + stub wings + B-8V20 rocket pods
	for side in [-1.0, 1.0]:
		var eng_m := CylinderMesh.new()
		eng_m.top_radius = 0.36; eng_m.bottom_radius = 0.40; eng_m.height = 2.9
		var eng := MeshInstance3D.new(); eng.mesh = eng_m; eng.material_override = mat_camo
		eng.rotation_degrees.x = 90.0
		eng.position = Vector3(side * 0.56, 3.05, -0.35)
		eng.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(eng)

		var ex_m := CylinderMesh.new(); ex_m.top_radius = 0.22; ex_m.bottom_radius = 0.28; ex_m.height = 0.65
		var ex := MeshInstance3D.new(); ex.mesh = ex_m; ex.material_override = mat_steel
		ex.rotation_degrees.x = 90.0
		ex.position = Vector3(side * 0.62, 3.05, 1.25)
		add_child(ex)

		# Side weapon pylon + cylindrical rocket pod
		var pylon := _box(Vector3(1.15, 0.16, 0.55), mat_camo)
		pylon.position = Vector3(side * 1.45, 1.68, -0.35)
		pylon.rotation_degrees.z = side * -12.0
		add_child(pylon)

		var pod_m := CylinderMesh.new(); pod_m.top_radius = 0.26; pod_m.bottom_radius = 0.26; pod_m.height = 1.65
		var pod := MeshInstance3D.new(); pod.mesh = pod_m; pod.material_override = mat_steel
		pod.rotation_degrees.x = 90.0
		pod.position = Vector3(side * 1.92, 1.42, -0.35)
		pod.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(pod)

		var insignia := _box(Vector3(0.04, 0.58, 0.96), mat_star)
		insignia.position = Vector3(side * 1.18, 1.92, 0.55)
		add_child(insignia)

	# Tapered cylindrical tail boom + horizontal stabilizers + swept vertical fin
	var boom_m := CylinderMesh.new()
	boom_m.top_radius = 0.24
	boom_m.bottom_radius = 0.54
	boom_m.height = 5.9
	var boom := MeshInstance3D.new()
	boom.mesh = boom_m
	boom.material_override = mat_camo
	boom.rotation_degrees.x = 90.0
	boom.position = Vector3(0.0, 2.28, 5.7)
	boom.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(boom)

	var hstab := _box(Vector3(2.8, 0.08, 0.62), mat_camo)
	hstab.position = Vector3(0.0, 2.26, 7.65)
	add_child(hstab)

	var fin := _box(Vector3(0.18, 1.95, 0.95), mat_camo)
	fin.position = Vector3(0.0, 3.15, 8.55)
	fin.rotation_degrees.x = 22.0
	add_child(fin)

	# Landing gear struts + wheels
	for gp in [Vector3(0.0, 0.42, -2.9), Vector3(-1.32, 0.42, 0.95), Vector3(1.32, 0.42, 0.95)]:
		var strut := _box(Vector3(0.10, 0.85, 0.10), mat_steel)
		strut.position = Vector3(gp.x * 0.85, 0.82, gp.z)
		strut.rotation_degrees.z = -18.0 * signf(gp.x)
		add_child(strut)
		var wheel := CylinderMesh.new()
		wheel.top_radius = 0.34; wheel.bottom_radius = 0.34; wheel.height = 0.22
		var wmi := MeshInstance3D.new()
		wmi.mesh = wheel
		wmi.material_override = mat_dark
		wmi.rotation_degrees.z = 90.0
		wmi.position = gp
		add_child(wmi)

	# Rotor mast + hub + 5 slim main blades
	var mast_m := CylinderMesh.new(); mast_m.top_radius = 0.16; mast_m.bottom_radius = 0.22; mast_m.height = 0.72
	var mast := MeshInstance3D.new(); mast.mesh = mast_m; mast.material_override = mat_steel
	mast.position = Vector3(0.0, 3.45, -0.05)
	add_child(mast)

	_main_rotor = Node3D.new()
	_main_rotor.position = Vector3(0.0, 3.82, -0.05)
	add_child(_main_rotor)
	var hub_m := CylinderMesh.new(); hub_m.top_radius = 0.42; hub_m.bottom_radius = 0.36; hub_m.height = 0.22
	var hub := MeshInstance3D.new(); hub.mesh = hub_m; hub.material_override = mat_dark
	_main_rotor.add_child(hub)
	for bi in 5:
		var ang := float(bi) * TAU / 5.0
		var blade := _box(Vector3(0.22, 0.04, 4.9), mat_dark)
		blade.position = Vector3(sin(ang) * 2.55, 0.0, cos(ang) * 2.55)
		blade.rotation.y = ang
		_main_rotor.add_child(blade)

	_tail_rotor = Node3D.new()
	_tail_rotor.position = Vector3(0.18, 3.88, 8.75)
	add_child(_tail_rotor)
	for ti in 3:
		var ang := float(ti) * TAU / 3.0
		var tb := _box(Vector3(0.04, 0.14, 1.05), mat_dark)
		tb.position = Vector3(0.0, sin(ang) * 0.50, cos(ang) * 0.50)
		tb.rotation.x = ang
		_tail_rotor.add_child(tb)

func set_parked_pos(pos: Vector3) -> void:
	# Start location moved with the reference base model; the old helipad
	# spot is inside the new checkpoint building.
	_parked_pos = pos
	if _phase == "parked" and not active:
		position = pos

func call_airstrike(target: Vector3) -> bool:
	if active:
		return false
	active = true
	_phase = "flying"
	_timer = 0.0
	_target_pos = target
	_gun_cd = 0.0
	_rocket_cd = 0.3
	return true

func tick(dt: float, zombie_sys: Node, proj_sys: Node, effects: Node, audio: Node) -> void:
	if _phase == "parked":
		_main_rotor.rotation.y += dt * 1.1
		return

	_main_rotor.rotation.y += dt * 26.0
	_tail_rotor.rotation.x += dt * 38.0
	_timer += dt

	if _phase == "flying":
		# Approach high and north of target so camera view of the BTR stays clear
		var wp := _target_pos + Vector3(-18.0, 19.0, -24.0)
		var delta := wp - position
		var dist := delta.length()
		if dist < 5.0:
			_phase = "strike"
			_timer = 0.0
		else:
			var dir := delta / dist
			position += dir * minf(dist, 34.0 * dt)
			rotation.y = atan2(-dir.x, -dir.z)
			rotation.x = -0.14
	elif _phase == "strike":
		# Wide, high combat orbit keeping far away from the camera-to-player sightline
		var ang := _timer * 0.95
		var orbit := _target_pos + Vector3(cos(ang) * 30.0, 18.5, -absf(sin(ang)) * 18.0 - 12.0)
		position = position.lerp(orbit, clampf(dt * 2.2, 0.0, 1.0))
		var look_d := (_target_pos - position).normalized()
		rotation.y = atan2(-look_d.x, -look_d.z)
		rotation.x = -0.06
		rotation.z = 0.22

		_gun_cd -= dt
		_rocket_cd -= dt
		if zombie_sys != null:
			var tgt: Dictionary = zombie_sys.find_nearest(_target_pos, 48.0)
			if not tgt.is_empty():
				var zp: Vector3 = (tgt["pos"] as Vector3) + Vector3(0.0, 0.8, 0.0)
				if _gun_cd <= 0.0 and proj_sys != null:
					_gun_cd = 0.09
					var mp := position + Vector3(0.0, -0.6, 0.0)
					var gdir := (zp - mp).normalized()
					proj_sys.spawn(mp, gdir, 105.0, 34.0, 0.0, "yakb")
					if effects != null:
						effects.spawn_muzzle_flash(mp, gdir, 0.9)
					if audio != null and audio.has_method("play_mg"):
						audio.play_mg(false)
				if _rocket_cd <= 0.0 and proj_sys != null:
					_rocket_cd = 0.95
					var rp := position + Vector3(1.5, -0.4, 0.0)
					var rdir := (zp - rp).normalized()
					proj_sys.spawn(rp, rdir, 64.0, 95.0, 4.8, "shell_s8")

		if _timer >= 10.5:
			_phase = "rtb"
			_timer = 0.0
			strike_completed.emit()
	elif _phase == "rtb":
		var delta := _parked_pos - position
		var dist := delta.length()
		if dist < 1.5:
			position = _parked_pos
			rotation = Vector3(0.0, -PI * 0.5, 0.0)
			_phase = "parked"
			active = false
		else:
			var dir := delta / dist
			position += dir * minf(dist, 30.0 * dt)
			rotation.y = atan2(-dir.x, -dir.z)
			rotation.x = 0.0
			rotation.z = 0.0

static func _box(sz: Vector3, mat: Material) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = sz
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return mi
