extends RefCounted
class_name GraphicsQualityManager

# Manages Low / Medium / High presets tailored for Samsung Galaxy Z Fold4 (GL Compatibility).
const PRESETS := ["low", "medium", "high"]

static func get_preset_label(preset: String) -> String:
	match preset:
		"low":
			return "НИЗКОЕ (FPS)"
		"high":
			return "ВЫСОКОЕ"
		_:
			return "СРЕДНЕЕ"

static func next_preset(current: String) -> String:
	var idx := PRESETS.find(current)
	if idx < 0:
		return "medium"
	return PRESETS[(idx + 1) % PRESETS.size()]

static func get_config(preset: String) -> Dictionary:
	match preset:
		"low":
			return {
				"id": "low",
				"shadows": false,
				"shadow_dist": 70.0,
				"wet_roads": false,
				"render_scale": 0.75,
				"fog_mult": 0.85,
				"headlight_enabled": false,
				"flash_light_enabled": false,
				"foliage_wind": 0.14,
				"particle_scale": 0.65,
			}
		"high":
			return {
				"id": "high",
				"shadows": true,
				"shadow_dist": 120.0,
				"wet_roads": true,
				"render_scale": 1.0,
				"fog_mult": 1.05,
				"headlight_enabled": true,
				"flash_light_enabled": true,
				"foliage_wind": 0.28,
				"particle_scale": 1.15,
			}
		_:
			return {
				"id": "medium",
				"shadows": true,
				"shadow_dist": 45.0,
				"wet_roads": true,
				"render_scale": 0.82,
				"fog_mult": 1.0,
				"headlight_enabled": true,
				"flash_light_enabled": true,
				"foliage_wind": 0.22,
				"particle_scale": 0.65,
			}

static func apply(preset: String, viewport: Viewport, sun: DirectionalLight3D, weather: Node, foliage: Node, effects: Node, player: Node) -> Dictionary:
	var cfg := get_config(preset)
	if viewport != null:
		viewport.scaling_3d_scale = float(cfg["render_scale"])
		viewport.msaa_3d = Viewport.MSAA_2X if preset == "high" else Viewport.MSAA_DISABLED
	if sun != null:
		sun.shadow_enabled = bool(cfg["shadows"])
		sun.directional_shadow_max_distance = float(cfg["shadow_dist"])
		sun.shadow_blur = 2.0 if preset == "high" else 1.6
	if weather != null and weather.has_method("set_wet_roads_enabled"):
		weather.set_wet_roads_enabled(bool(cfg["wet_roads"]))
	if foliage != null and foliage.has_method("set_wind_strength"):
		foliage.set_wind_strength(float(cfg["foliage_wind"]))
	if effects != null and effects.has_method("set_quality"):
		effects.set_quality(bool(cfg["flash_light_enabled"]), float(cfg["particle_scale"]))
	if player != null and player.has_method("set_headlights_enabled"):
		player.set_headlights_enabled(bool(cfg["headlight_enabled"]))
	return cfg
