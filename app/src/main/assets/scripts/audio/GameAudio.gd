extends Node
class_name GameAudio

# Backward-compatible audio facade routed through AudioManager buses (SFX, Ambient, UI).
var muted: bool = false
var manager: AudioManager

func _ready() -> void:
	manager = AudioManager.new()
	manager.name = "AudioManager"
	add_child(manager)
	manager.set_muted(muted)

func set_muted(m: bool) -> void:
	muted = m
	if manager != null:
		manager.set_muted(m)

func set_bus_volume(bus_name: String, linear: float) -> void:
	if manager != null:
		manager.set_bus_volume(bus_name, linear)

func get_bus_volume(bus_name: String) -> float:
	if manager != null:
		return manager.get_bus_volume(bus_name)
	return 0.85

func set_listener_pos(pos: Vector3) -> void:
	if manager != null:
		manager.set_listener_pos(pos)

func set_weather_ambient(mode: String) -> void:
	if manager != null:
		manager.set_weather_ambient(mode)

func update_engine(speed_ratio: float, throttle: float, is_heavy: bool, active: bool) -> void:
	if manager != null:
		manager.update_engine(speed_ratio, throttle, is_heavy, active)

func play_cannon(is_30mm: bool) -> void:
	if manager != null:
		manager.play_sfx("cannon_30" if is_30mm else "cannon_120", 0.0 if is_30mm else 2.0, randf_range(0.95, 1.05))
	if not is_30mm:
		# T-72 autoloader: carousel clank + rammer, ~2.5 s after the shot.
		get_tree().create_timer(2.5).timeout.connect(func(): manager.play_sfx("reload", -2.0, 0.7))
		get_tree().create_timer(4.5).timeout.connect(func(): manager.play_sfx("reload", -4.0, 0.55))

func play_mg(is_ak: bool) -> void:
	if manager != null:
		manager.play_sfx("ak" if is_ak else "mg", -5.0 if is_ak else -3.0, randf_range(0.92, 1.08), "mg", 0.065)

func play_explosion(big: bool) -> void:
	if manager != null:
		manager.play_sfx("explosion", 2.0 if big else -2.0, randf_range(0.85, 1.05))

func play_reload() -> void:
	if manager != null:
		manager.play_sfx("reload", -4.0, 1.0)

func play_zombie_at(kind: String, world_pos: Vector3) -> void:
	if manager != null:
		manager.play_zombie_at(kind, world_pos)

func play_zombie_hit() -> void:
	if manager != null:
		manager.play_sfx("hit", -11.0, randf_range(0.9, 1.15), "hit", 0.14)

func play_ram(intensity: float = 1.0) -> void:
	if manager != null:
		var db := lerpf(-9.0, -1.5, clampf(intensity, 0.0, 1.5) / 1.5)
		manager.play_sfx("ram", db, randf_range(0.88, 1.12), "ram", 0.12)

func play_ui_click() -> void:
	if manager != null:
		manager.play_ui("ui_click", -6.0, randf_range(0.96, 1.04))

func play_purchase(ok: bool) -> void:
	if manager != null:
		if ok:
			manager.play_ui("ui_buy", -3.0, 1.0)
		else:
			manager.play_ui("ui_err", -4.0, 1.0)
