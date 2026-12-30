extends Node3D
class_name WeatherSystem

# Dynamic weather: the game itself drifts between clear / cloudy / rain /
# ash storm with a living wind (direction, strength, gusts). The player no
# longer picks the weather.
var mode: String = "clear"
var wind_vector: Vector3 = Vector3(2.4, 0.0, 1.0)
var wind_strength: float = 0.25
var _wind_dir: float = 0.4
var _wind_base: float = 2.6
var _wind_timer: float = 6.0
var _weather_timer: float = 95.0
var _blend_from: Dictionary = {}
var _blend_to: Dictionary = {}
var _blend_t: float = 1.0
var _time: float = 0.0

const PRESETS := {
	"clear": {"bg": Color(0.30, 0.36, 0.42), "amb": Color(0.64, 0.67, 0.70), "amb_e": 0.42,
		"fog": Color(0.46, 0.48, 0.50), "fog_d": 0.0014, "sun": Color(1.0, 0.94, 0.84), "sun_e": 1.05, "wind": 2.6},
	"cloudy": {"bg": Color(0.20, 0.24, 0.30), "amb": Color(0.58, 0.62, 0.68), "amb_e": 0.42,
		"fog": Color(0.34, 0.38, 0.44), "fog_d": 0.0022, "sun": Color(0.88, 0.90, 0.94), "sun_e": 0.88, "wind": 4.2},
	"rain": {"bg": Color(0.12, 0.15, 0.19), "amb": Color(0.48, 0.54, 0.62), "amb_e": 0.44,
		"fog": Color(0.20, 0.25, 0.31), "fog_d": 0.0060, "sun": Color(0.76, 0.82, 0.90), "sun_e": 0.82, "wind": 6.0},
	"ash_storm": {"bg": Color(0.16, 0.11, 0.09), "amb": Color(0.56, 0.40, 0.28), "amb_e": 0.44,
		"fog": Color(0.26, 0.18, 0.14), "fog_d": 0.0046, "sun": Color(1.0, 0.70, 0.46), "sun_e": 0.92, "wind": 8.5},
}
var sun_light: DirectionalLight3D = null
var fill_light: DirectionalLight3D = null
var world_env: WorldEnvironment = null
var road_meshes: Array[MeshInstance3D] = []

var _rain_mmi: MultiMeshInstance3D = null
var _ash_mmi: MultiMeshInstance3D = null
var _ash_mat: StandardMaterial3D = null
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
	_ash_mat = ash_mat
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
	if not PRESETS.has(new_mode):
		new_mode = "clear"
	_blend_from = _current_preset()
	mode = new_mode
	_blend_to = PRESETS[mode]
	_blend_t = 0.0
	_rain_mmi.visible = (mode == "rain")
	if _ash_mat != null:
		if mode == "ash_storm":
			_ash_mat.albedo_color = Color(1.0, 0.45, 0.14)
			_ash_mat.emission_energy_multiplier = 2.0
		else:
			_ash_mat.albedo_color = Color(0.62, 0.58, 0.48)
			_ash_mat.emission_energy_multiplier = 0.0
	_ash_mmi.visible = true # ash in storms, wind-blown dust/leaves otherwise
	_apply_road_wetness()
	var bus := get_node_or_null("/root/EventBus")
	if bus != null:
		bus.emit_signal("weather_changed", mode)

func _current_preset() -> Dictionary:
	if _blend_t < 1.0 and not _blend_from.is_empty():
		return _lerp_preset(_blend_from, _blend_to, _blend_t)
	return PRESETS[mode]

func _lerp_preset(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	return {
		"bg": (a["bg"] as Color).lerp(b["bg"], t), "amb": (a["amb"] as Color).lerp(b["amb"], t),
		"amb_e": lerpf(float(a["amb_e"]), float(b["amb_e"]), t),
		"fog": (a["fog"] as Color).lerp(b["fog"], t), "fog_d": lerpf(float(a["fog_d"]), float(b["fog_d"]), t),
		"sun": (a["sun"] as Color).lerp(b["sun"], t), "sun_e": lerpf(float(a["sun_e"]), float(b["sun_e"]), t),
		"wind": lerpf(float(a["wind"]), float(b["wind"]), t),
	}

func _apply_preset(pr: Dictionary) -> void:
	if world_env != null and world_env.environment != null:
		var env := world_env.environment
		env.background_color = pr["bg"]
		env.ambient_light_color = pr["amb"]
		env.ambient_light_energy = float(pr["amb_e"])
		env.fog_enabled = true
		env.fog_light_color = pr["fog"]
		env.fog_density = float(pr["fog_d"])
	if sun_light != null and _flash_energy <= 0.0:
		sun_light.light_color = pr["sun"]
		sun_light.light_energy = float(pr["sun_e"])
	_wind_base = float(pr["wind"])

func _pick_next_weather() -> String:
	var roll := randf()
	match mode:
		"clear":
			return "cloudy" if roll < 0.75 else "ash_storm"
		"cloudy":
			return "rain" if roll < 0.55 else "clear"
		"rain":
			return "cloudy" if roll < 0.8 else "ash_storm"
		_:
			return "cloudy" if roll < 0.6 else "clear"

func set_wet_roads_enabled(enabled: bool) -> void:
	_wet_roads_enabled = enabled
	_apply_road_wetness()

func get_headlight_factor() -> float:
	match mode:
		"rain":
			return 1.35
		"ash_storm":
			return 1.15
		"cloudy":
			return 0.75
		_:
			return 0.45

func _apply_road_wetness() -> void:
	var is_wet := (mode == "rain" and _wet_roads_enabled)
	AtmosphereBuilder.set_wetness(1.0 if is_wet else 0.35)
	for pair in _road_mat_pairs:
		var rm: MeshInstance3D = pair["mesh"]
		if rm != null and is_instance_valid(rm):
			rm.material_override = pair["wet"] if is_wet else pair["dry"]

func tick(dt: float, center_pos: Vector3) -> void:
	_time += dt
	# --- Dynamic weather transitions ---
	_weather_timer -= dt
	if _weather_timer <= 0.0:
		_weather_timer = randf_range(80.0, 150.0)
		set_weather(_pick_next_weather())
	if _blend_t < 1.0:
		_blend_t = minf(1.0, _blend_t + dt / 9.0)
		_apply_preset(_lerp_preset(_blend_from, _blend_to, _blend_t))
	# --- Living wind: direction veers, strength gusts ---
	_wind_timer -= dt
	if _wind_timer <= 0.0:
		_wind_timer = randf_range(5.0, 11.0)
		_wind_dir += randf_range(-0.55, 0.55)
	var gust := 0.72 + 0.28 * sin(_time * 0.9) + 0.18 * sin(_time * 2.7 + 1.3)
	var spd := _wind_base * clampf(gust, 0.35, 1.25)
	wind_vector = Vector3(cos(_wind_dir), 0.0, sin(_wind_dir)) * spd
	wind_strength = clampf(spd / 11.0, 0.05, 1.0)
	if mode == "rain":
		_lightning_timer -= dt
		if _lightning_timer <= 0.0:
			_lightning_timer = randf_range(7.0, 16.0)
			_flash_energy = 2.4
		if _flash_energy > 0.0:
			_flash_energy = maxf(0.0, _flash_energy - dt * 7.5)
			if sun_light != null:
				sun_light.light_energy = minf(1.25 + _flash_energy * 0.45, 1.85)
		var mm := _rain_mmi.multimesh
		var tilt := Basis(Vector3.FORWARD, clampf(wind_vector.x * 0.035, -0.4, 0.4)) * Basis(Vector3.RIGHT, clampf(-wind_vector.z * 0.035, -0.4, 0.4))
		for i in _drops.size():
			var p := _drops[i]
			p.y -= 34.0 * dt
			p.x += wind_vector.x * 0.85 * dt
			p.z += wind_vector.z * 0.85 * dt
			if p.y < 0.0 or absf(p.x) > 46.0 or absf(p.z) > 46.0:
				p.y = randf_range(22.0, 29.0)
				p.x = randf_range(-42.0, 42.0) - wind_vector.x * 1.2
				p.z = randf_range(-42.0, 42.0) - wind_vector.z * 1.2
			_drops[i] = p
			mm.set_instance_transform(i, Transform3D(tilt, Vector3(center_pos.x + p.x, p.y, center_pos.z + p.z)))
	# Wind-blown ash (storm) or dust/leaves (calm weather)
	var amm := _ash_mmi.multimesh
	var density := 1.0 if mode == "ash_storm" else (0.45 if mode == "cloudy" else 0.25)
	for i in _ashes.size():
		var p := _ashes[i]
		p.x += (wind_vector.x * 1.15 + sin(_time * 2.0 + float(i)) * 0.8) * dt
		p.z += (wind_vector.z * 1.15 + cos(_time * 1.7 + float(i) * 0.7) * 0.8) * dt
		p.y += (sin(p.x * 0.4 + float(i)) * 1.1 - (1.1 if mode == "ash_storm" else 0.35)) * dt
		if p.y < 0.15 or absf(p.x) > 44.0 or absf(p.z) > 44.0:
			p.x = randf_range(-42.0, 42.0) - wind_vector.x * 3.0
			p.z = randf_range(-42.0, 42.0) - wind_vector.z * 3.0
			p.y = randf_range(1.0, 15.0)
		_ashes[i] = p
		var sc := density if (float(i) / float(_ashes.size())) < density else 0.0001
		amm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * sc), Vector3(center_pos.x + p.x, p.y, center_pos.z + p.z)))
