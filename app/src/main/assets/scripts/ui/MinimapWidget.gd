extends Control
class_name MinimapWidget

# Compact tactical radar/minimap drawn procedurally with zero texture overhead.
# Shows roads, base/village/city districts, allies, boss/horde, low-ammo crates, and objective.

const MAP_MIN_X := -1445.0
const MAP_MAX_X := 148.0
const MAP_MIN_Z := -128.0
const MAP_MAX_Z := 320.0 # includes Stary Gorod north of the highway

var _player_pos: Vector3 = Vector3(-1406.0, 0.0, 1.0)
var _player_yaw: float = -PI * 0.5
var _obj_pos: Vector3 = Vector3(-1380.0, 0.0, 0.0)
var _has_obj: bool = true
var _low_ammo: bool = false
var _allies: Array[Vector3] = []
var _ammo_crates: Array[Vector3] = []
var _horde_markers: Array[Vector3] = []
var _boss_pos: Vector3 = Vector3.ZERO
var _has_boss: bool = false
var _pulse: float = 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(140.0, 110.0)

func update_data(
	player: Node,
	zombie_sys: Node,
	infantry: Node,
	tigr_sup: Node,
	cmd_tigr: Node,
	world_physics: Node,
	obj_pos: Vector3,
	has_obj: bool
) -> void:
	_obj_pos = obj_pos
	_has_obj = has_obj
	_allies.clear()
	_ammo_crates.clear()
	_horde_markers.clear()
	_has_boss = false

	if player != null:
		_player_pos = player.position
		_player_yaw = float(player.hull_yaw)
		var mx_a := maxi(1, int(player.max_ammo))
		_low_ammo = (float(player.ammo) / float(mx_a)) <= 0.25

	if infantry != null and infantry.has_method("get_alive_positions"):
		for s in infantry.get_alive_positions():
			_allies.append(s["pos"] as Vector3)
	if tigr_sup != null and tigr_sup.visible and String(tigr_sup.state) != "hidden":
		_allies.append(tigr_sup.position)
	if cmd_tigr != null and cmd_tigr.visible and String(cmd_tigr.state) != "hidden":
		_allies.append(cmd_tigr.position)

	if world_physics != null and _low_ammo:
		for c in world_physics.crates:
			if bool(c["alive"]) and String(c["kind"]) == "ammo":
				_ammo_crates.append(Vector3(float(c["x"]), 0.0, float(c["z"])))

	if zombie_sys != null:
		var z_list: Array = zombie_sys.zombies
		var step := 6
		for i in range(0, z_list.size(), step):
			var z: Dictionary = z_list[i]
			if not bool(z["alive"]):
				continue
			if String(z["kind"]) == "boss":
				_boss_pos = z["pos"]
				_has_boss = true
			elif String(z["zone"]) == "horde" or (z["pos"] as Vector3).distance_squared_to(_player_pos) < 8100.0:
				if _horde_markers.size() < 48:
					_horde_markers.append(z["pos"])
	queue_redraw()

func _process(dt: float) -> void:
	_pulse += dt * 4.5

func _to_map(wx: float, wz: float, sz: Vector2) -> Vector2:
	var pad := 6.0
	var uw := maxf(10.0, sz.x - pad * 2.0)
	var uh := maxf(10.0, sz.y - pad * 2.0)
	var u := clampf((wx - MAP_MIN_X) / (MAP_MAX_X - MAP_MIN_X), 0.0, 1.0)
	var v := clampf((wz - MAP_MIN_Z) / (MAP_MAX_Z - MAP_MIN_Z), 0.0, 1.0)
	return Vector2(pad + u * uw, pad + v * uh)

func _draw() -> void:
	var sz := size
	if sz.x < 40.0 or sz.y < 40.0:
		return

	# Backdrop panel & amber border
	draw_rect(Rect2(Vector2.ZERO, sz), Color(0.04, 0.06, 0.08, 0.84), true)
	draw_rect(Rect2(Vector2.ZERO, sz), Color(0.95, 0.66, 0.22, 0.72), false, 2.0)

	# District zones (Base, Mashgorodok, Miass)
	var base_a := _to_map(-1442.0, -71.0, sz)
	var base_b := _to_map(-1376.0, 25.0, sz)
	draw_rect(Rect2(base_a, base_b - base_a), Color(0.18, 0.30, 0.18, 0.45), true)

	var vil_a := _to_map(-348.0, -40.0, sz)
	var vil_b := _to_map(-212.0, 40.0, sz)
	draw_rect(Rect2(vil_a, vil_b - vil_a), Color(0.32, 0.28, 0.18, 0.38), true)

	var city_a := _to_map(-145.0, -105.0, sz)
	var city_b := _to_map(142.0, 98.0, sz)
	draw_rect(Rect2(city_a, city_b - city_a), Color(0.24, 0.26, 0.30, 0.48), true)

	# Main highway + Miass cross streets
	var hw_col := Color(0.54, 0.56, 0.58, 0.85)
	draw_line(_to_map(-1422.0, 0.0, sz), _to_map(140.0, 0.0, sz), hw_col, 3.0)
	for cx in [-74.0, -42.0, -15.0, 25.0, 68.0, 103.0]:
		draw_line(_to_map(cx, -100.0, sz), _to_map(cx, 95.0, sz), Color(0.45, 0.47, 0.50, 0.70), 1.6)
	for cz in [-81.0, -59.0, -34.0, 38.0, 58.0]:
		draw_line(_to_map(-140.0, cz, sz), _to_map(140.0, cz, sz), Color(0.45, 0.47, 0.50, 0.70), 1.6)
	# Landmarks: Medeo mall in Mashgorodok, plant management, ZiS-5V, DK
	draw_circle(_to_map(-272.0, -27.0, sz), 2.8, Color(0.30, 0.65, 0.98, 0.95))
	draw_circle(_to_map(-85.0, 28.0, sz), 2.6, Color(0.35, 0.75, 0.85, 0.95))
	draw_circle(_to_map(-59.0, -9.0, sz), 2.6, Color(0.45, 0.90, 0.45, 0.95))
	draw_circle(_to_map(88.0, -13.0, sz), 3.0, Color(0.98, 0.80, 0.35, 0.98))

	# Horde cluster dots
	for hp in _horde_markers:
		draw_circle(_to_map(hp.x, hp.z, sz), 1.8, Color(0.95, 0.26, 0.20, 0.78))

	# Ammo crates when ammo <= 25%
	if _low_ammo:
		var ar := 2.4 + 1.0 * absf(sin(_pulse * 1.4))
		for ap in _ammo_crates:
			draw_circle(_to_map(ap.x, ap.z, sz), ar, Color(0.32, 0.96, 0.42, 0.95))

	# Allies
	for al in _allies:
		draw_circle(_to_map(al.x, al.z, sz), 2.4, Color(0.42, 0.78, 1.0, 0.95))

	# Boss marker
	if _has_boss:
		var bp := _to_map(_boss_pos.x, _boss_pos.z, sz)
		draw_circle(bp, 4.2 + sin(_pulse) * 1.1, Color(1.0, 0.16, 0.14, 0.98))
		draw_circle(bp, 2.0, Color(1.0, 0.90, 0.30, 1.0))

	# Objective pulsing diamond
	var pp := _to_map(_player_pos.x, _player_pos.z, sz)
	if _has_obj:
		var op := _to_map(_obj_pos.x, _obj_pos.z, sz)
		draw_line(pp, op, Color(1.0, 0.74, 0.22, 0.35), 1.0)
		var dr := 4.0 + 1.2 * sin(_pulse)
		var pts := PackedVector2Array([
			op + Vector2(0, -dr), op + Vector2(dr, 0),
			op + Vector2(0, dr), op + Vector2(-dr, 0)
		])
		draw_colored_polygon(pts, Color(1.0, 0.76, 0.18, 0.96))

	# Player directional triangle (world -Z is forward, yaw=0 points up)
	var fwd_m := Vector2(-sin(_player_yaw), -cos(_player_yaw))
	var right_m := Vector2(-fwd_m.y, fwd_m.x)
	var tri := PackedVector2Array([
		pp + fwd_m * 6.0,
		pp - fwd_m * 4.0 + right_m * 4.0,
		pp - fwd_m * 4.0 - right_m * 4.0,
	])
	draw_colored_polygon(tri, Color(0.95, 0.98, 1.0, 1.0))
