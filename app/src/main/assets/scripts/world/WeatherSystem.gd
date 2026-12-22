extends Node3D
class_name WeatherSystem

var mode: String = "clear"
var sun_light: DirectionalLight3D = null
var fill_light: DirectionalLight3D = null
var world_env: WorldEnvironment = null
var road_meshes: Array[MeshInstance3D] = []

var _rain_mmi: MultiMeshInstance3D = null
var _ash_mmi: MultiMeshInstance3D = null
var _drops: Array[Vector3] = []
var _ashes: Array[Vector3] = []
var _lightning_timer: float = 8.0
var _flash_energy: float = 0.0
var _road_mat_pairs: Array[Dictionary] = []
var _wet_roads_enabled: bool = true
var _hide_xf := Transform3D(Basis().scaled(Vector3(0.0001, 0.0001, 0.0001)), Vector3(0.0, -100.0, 0.0))

func setup(p_sun: DirectionalLight3D, p_fill: DirectionalLight3D, p_env: WorldEnvironment, p_roads: Array) -> void:
	sun_light = p_sun
	fill_light = p_fill
	world_env = p_env
	road_meshes.clear()
	_road_mat_pairs.clear()
	for r in p_roads:
		if r is MeshInstance3D and is_instance_valid(r):
			var rm := r as MeshInstance3D
			road_meshes.append(rm)
			var base_mat := rm.material_override
			if base_mat == null and rm.mesh != null and rm.mesh.get_surface_count() > 0:
				base_mat = rm.get_active_material(0)
			if base_mat is StandardMaterial3D:
				var dry_mat := (base_mat as StandardMaterial3D).duplicate() as StandardMaterial3D
				var wet_mat := (base_mat as StandardMaterial3D).duplicate() as StandardMaterial3D
				wet_mat.roughness = minf(dry_mat.roughness, 0.24)
				wet_mat.metallic = maxf(dry_mat.metallic, 0.16)
				wet_mat.metallic_specular = 0.78
				wet_mat.albedo_color = dry_mat.albedo_color * Color(0.76, 0.79, 0.85)
				_road_mat_pairs.append({"mesh": rm, "dry": dry_mat, "wet": wet_mat})

	var rain_bm := BoxMesh.new()
	rain_bm.size = Vector3(0.035, 1.45, 0.035)
	var rain_mat := StandardMaterial3D.new()
	rain_mat.albedo_color = Color(0.72, 0.82, 0.94, 0.55)
	rain_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rain_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var r_mm := MultiMesh.new()
	r_mm.transform_format = MultiMesh.TRANSFORM_3D
	r_mm.mesh = rain_bm
	r_mm.instance_count = 320
	for i in 320:
		r_mm.set_instance_transform(i, _hide_xf)
		_drops.append(Vector3(randf_range(-42.0, 42.0), randf_range(0.5, 28.0), randf_range(-42.0, 42.0)))
	_rain_mmi = MultiMeshInstance3D.new()
	_rain_mmi.multimesh = r_mm
	_rain_mmi.material_override = rain_mat
	_rain_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_rain_mmi)

	var ash_bm := BoxMesh.new()
	ash_bm.size = Vector3(0.14, 0.14, 0.14)
	var ash_mat := StandardMaterial3D.new()
	ash_mat.albedo_color = Color(1.0, 0.45, 0.14)
	ash_mat.emission_enabled = true
	ash_mat.emission = Color(1.0, 0.42, 0.10)
	ash_mat.emission_energy_multiplier = 2.0
	var a_mm := MultiMesh.new()
	a_mm.transform_format = MultiMesh.TRANSFORM_3D
	a_mm.mesh = ash_bm
	a_mm.instance_count = 160
	for i in 160:
		a_mm.set_instance_transform(i, _hide_xf)
		_ashes.append(Vector3(randf_range(-42.0, 42.0), randf_range(0.5, 18.0), randf_range(-42.0, 42.0)))
	_ash_mmi = MultiMeshInstance3D.new()
	_ash_mmi.multimesh = a_mm
	_ash_mmi.material_override = ash_mat
	_ash_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ash_mmi)

	set_weather(mode)

func set_weather(new_mode: String) -> void:
	mode = new_mode
	_rain_mmi.visible = (mode == "rain")
	_ash_mmi.visible = (mode == "ash_storm")

	if world_env != null and world_env.environment != null:
		var env := world_env.environment
		match mode:
			"rain":
				env.background_color = Color(0.12, 0.15, 0.19)
				env.ambient_light_color = Color(0.48, 0.54, 0.62)
				env.ambient_light_energy = 0.44
				env.fog_enabled = true
				env.fog_light_color = Color(0.20, 0.25, 0.31)
				env.fog_density = 0.0034
			"ash_storm":
				env.background_color = Color(0.16, 0.11, 0.09)
				env.ambient_light_color = Color(0.56, 0.40, 0.28)
				env.ambient_light_energy = 0.44
				env.fog_enabled = true
				env.fog_light_color = Color(0.26, 0.18, 0.14)
				env.fog_density = 0.0046
			_:
				env.background_color = Color(0.24, 0.34, 0.46)
				env.ambient_light_color = Color(0.68, 0.74, 0.80)
				env.ambient_light_energy = 0.42
				env.fog_enabled = true
				env.fog_light_color = Color(0.46, 0.52, 0.58)
				env.fog_density = 0.0014

	if sun_light != null:
		match mode:
			"rain":
				sun_light.light_color = Color(0.76, 0.82, 0.90)
				sun_light.light_energy = 0.82
			"ash_storm":
				sun_light.light_color = Color(1.0, 0.70, 0.46)
				sun_light.light_energy = 0.92
			_:
				sun_light.light_color = Color(1.0, 0.94, 0.84)
				sun_light.light_energy = 1.05

	_apply_road_wetness()
	var bus := get_node_or_null("/root/EventBus")
	if bus != null:
		bus.emit_signal("weather_changed", mode)

func set_wet_roads_enabled(enabled: bool) -> void:
	_wet_roads_enabled = enabled
	_apply_road_wetness()

func get_headlight_factor() -> float:
	match mode:
		"rain":
			return 1.35
		"ash_storm":
			return 1.15
		_:
			return 0.45

func _apply_road_wetness() -> void:
	var is_wet := (mode == "rain" and _wet_roads_enabled)
	for pair in _road_mat_pairs:
		var rm: MeshInstance3D = pair["mesh"]
		if rm != null and is_instance_valid(rm):
			rm.material_override = pair["wet"] if is_wet else pair["dry"]

func cycle_weather() -> String:
	match mode:
		"clear":
			set_weather("rain")
		"rain":
			set_weather("ash_storm")
		_:
			set_weather("clear")
	return mode

func tick(dt: float, center_pos: Vector3) -> void:
	if mode == "rain":
		_lightning_timer -= dt
		if _lightning_timer <= 0.0:
			_lightning_timer = randf_range(7.0, 16.0)
			_flash_energy = 2.4
		if _flash_energy > 0.0:
			_flash_energy = maxf(0.0, _flash_energy - dt * 7.5)
			if sun_light != null:
				sun_light.light_energy = 1.25 + _flash_energy

		var mm := _rain_mmi.multimesh
		var tilt := Basis(Vector3.FORWARD, 0.16)
		for i in _drops.size():
			var p := _drops[i]
			p.y -= 34.0 * dt
			p.x += 4.5 * dt
			if p.y < 0.0:
				p.y = randf_range(22.0, 29.0)
				p.x = randf_range(-42.0, 42.0)
				p.z = randf_range(-42.0, 42.0)
			_drops[i] = p
			mm.set_instance_transform(i, Transform3D(tilt, Vector3(center_pos.x + p.x, p.y, center_pos.z + p.z)))
	elif mode == "ash_storm":
		var mm := _ash_mmi.multimesh
		for i in _ashes.size():
			var p := _ashes[i]
			p.x += 6.5 * dt
			p.y += sin(p.x * 0.4 + float(i)) * 1.4 * dt - 1.1 * dt
			if p.y < 0.2 or p.x > 42.0:
				p.x = randf_range(-42.0, -10.0)
				p.y = randf_range(2.0, 16.0)
				p.z = randf_range(-42.0, 42.0)
			_ashes[i] = p
			mm.set_instance_transform(i, Transform3D(Basis(), Vector3(center_pos.x + p.x, p.y, center_pos.z + p.z)))
