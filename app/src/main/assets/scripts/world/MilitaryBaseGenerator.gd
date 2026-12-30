extends RefCounted
class_name MilitaryBaseGenerator

## Russian army base, early 2020s, as the game start location.
## Own procedural work only (no external assets/logos): modular
## barracks with clamped parallax windows, parade ground, tent town,
## repair park, fuel/storage, checkpoint and an apocalypse breach.
## Everything batches into MultiMesh kinds (INSTANCE_CUSTOM for
## windows/beacons); parked vehicles are the project's original GLB
## builders, soldiers stay the existing models (BaseSoldierLife).
##
## Contract preserved: spawn (-1406,1) at the parade-ground edge,
## east gate corridor z -4.4..5.6, repair pad, helipad, boom pivot
## and upgrade spots. GeoAlign flat rect covers the base, so
## sample_ground_height stays <= 0 here; forest ring is placed
## outside PERIMETER by MilitaryBaseBuilder.

const PERIMETER := Rect2(-1448.0, -82.0, 76.0, 124.0) # x,z,w,d
const SPAWN_POS := Vector3(-1406.0, 0.0, 1.0)
const GATE_POS := Vector3(-1372.0, 0.0, 0.0)
const GATE_Z := Vector2(-4.4, 5.6)
const BREACH_X := Vector2(-1421.0, -1413.0) # south wall breach
const REPAIR_PAD_POS := Vector3(-1393.9, 0.0, -24.7)
const HELIPAD_POS := Vector3(-1430.45, 0.0, 6.75)

static var stats: Dictionary = {}
static var _xf: Dictionary = {}
static var _col: Dictionary = {}
static var _custom: Dictionary = {}
static var _physics: Node = null

const WINDOW_SHADER := """
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic;
varying float cell;
varying float emit;
varying vec3 tangent_w;
varying vec3 bitangent_w;
varying vec3 normal_w;
void vertex() {
	cell = INSTANCE_CUSTOM.x;
	emit = INSTANCE_CUSTOM.y;
	tangent_w = normalize((MODEL_MATRIX * vec4(1.0, 0.0, 0.0, 0.0)).xyz);
	bitangent_w = normalize((MODEL_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	normal_w = normalize((MODEL_MATRIX * vec4(0.0, 0.0, 1.0, 0.0)).xyz);
}
void fragment() {
	vec3 view_w = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float facing = clamp(dot(view_w, normal_w), 0.25, 1.0);
	vec2 shift = vec2(dot(view_w, tangent_w), dot(view_w, bitangent_w));
	shift = clamp(shift * 0.045 / facing, vec2(-0.05), vec2(0.05));
	vec2 inset = smoothstep(vec2(0.06), vec2(0.16), UV)
		* smoothstep(vec2(0.94), vec2(0.84), UV);
	vec2 uv = UV - shift * inset.x * inset.y;
	vec2 cell_uv = (uv + vec2(mod(cell, 2.0), floor(cell / 2.0))) * 0.5;
	vec4 tex = texture(atlas, cell_uv);
	ALBEDO = tex.rgb;
	ROUGHNESS = 0.35;
	SPECULAR = 0.65;
	EMISSION = tex.rgb * emit;
}
"""

const SMOKE_SHADER := """
shader_type spatial;
render_mode diffuse_lambert, depth_prepass_alpha, cull_disabled;
varying float phase;
void vertex() { phase = INSTANCE_CUSTOM.x; }
void fragment() {
	float pulse = 0.75 + 0.25 * sin(TIME * 0.7 + phase * 6.2831);
	vec2 d = UV - vec2(0.5);
	float fall = smoothstep(0.5, 0.08, length(d));
	ALBEDO = COLOR.rgb;
	ALPHA = COLOR.a * fall * pulse;
	ROUGHNESS = 1.0;
}
"""

const BEACON_SHADER := """
shader_type spatial;
render_mode diffuse_lambert;
varying float phase;
void vertex() { phase = INSTANCE_CUSTOM.x; }
void fragment() {
	float blink = step(0.72, fract(TIME * 0.45 + phase));
	ALBEDO = vec3(0.45, 0.08, 0.06);
	EMISSION = vec3(1.0, 0.16, 0.10) * blink * 2.4;
	ROUGHNESS = 0.4;
}
"""

static func _reset() -> void:
	_xf = {}
	_col = {}
	_custom = {}
	stats = {"draw_calls": 0, "instances": 0, "barracks": 0, "tents": 0,
		"hangars": 0, "towers": 0, "fence_panels": 0, "windows": 0,
		"lit_windows": 0, "beacons": 0, "crates": 0, "containers": 0,
		"fuel_tanks": 0, "collisions": 0, "breach": 1, "lived": 0,
		"benches": 0, "generators": 0, "hedgehogs": 0, "smoke": 0,
		"sandbag_line": 0, "route_width": 10.0}

static func _put(kind: String, pos: Vector3, scl: Vector3,
		yaw: float = 0.0, tint: Color = Color.WHITE,
		custom: Color = Color(0, 0, 0, 1)) -> void:
	if not _xf.has(kind):
		_xf[kind] = []
		_col[kind] = []
		_custom[kind] = []
	(_xf[kind] as Array).append(Transform3D(
		Basis(Vector3.UP, yaw).scaled(scl), pos))
	(_col[kind] as Array).append(tint)
	(_custom[kind] as Array).append(custom)

static func _put_basis(kind: String, pos: Vector3, basis: Basis,
		tint: Color = Color.WHITE) -> void:
	if not _xf.has(kind):
		_xf[kind] = []
		_col[kind] = []
		_custom[kind] = []
	(_xf[kind] as Array).append(Transform3D(basis, pos))
	(_col[kind] as Array).append(tint)
	(_custom[kind] as Array).append(Color(0, 0, 0, 1))

static func _flat(kind: String, pos: Vector3, size: Vector2,
		yaw: float = 0.0, tint: Color = Color.WHITE) -> void:
	var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -PI * 0.5)
	_put_basis(kind, pos, b.scaled(Vector3(size.x, size.y, 1.0)), tint)

static func _collide(cx: float, cz: float, hw: float, hd: float,
		h: float = 4.0) -> void:
	if _physics != null and _physics.has_method("register_box"):
		_physics.register_box(cx, cz, hw, hd, h)
		stats["collisions"] = int(stats["collisions"]) + 1

static func build(parent: Node3D, physics: Node) -> Dictionary:
	_reset()
	_physics = physics
	var root := Node3D.new()
	root.name = "MilitaryBaseGenerator"
	parent.add_child(root)
	_ground_and_roads()
	_perimeter()
	_checkpoint()
	_barracks_zone()
	_parade_ground()
	_tent_town()
	_repair_park(root)
	_fuel_and_storage()
	_apocalypse()
	_lived_in()
	_finish(root)
	stats["ground_h"] = GeoAlign.sample_ground_height(SPAWN_POS.x, SPAWN_POS.z)
	stats["spawn"] = SPAWN_POS
	stats["gate_z"] = GATE_Z
	print("[BASE] MilitaryBaseGenerator: ", stats)
	return {"root": root, "spawn_pos": SPAWN_POS, "gate_pos": GATE_POS,
		"repair_pad_pos": REPAIR_PAD_POS, "helipad_pos": HELIPAD_POS,
		"stats": stats}

static func _ground_and_roads() -> void:
	var c := PERIMETER.get_center()
	# Levelled concrete apron + asphalt strips; route spawn->gate (z=0)
	# stays a clean readable corridor to the highway and the city.
	_put("apron", Vector3(c.x, 0.03, c.y),
		Vector3(PERIMETER.size.x, 0.06, PERIMETER.size.y))
	_put("asphalt", Vector3(-1410.0, 0.07, 0.0), Vector3(76.0, 0.05, 9.0))
	_put("asphalt", Vector3(-1410.0, 0.07, -34.0), Vector3(76.0, 0.05, 7.0))
	_put("asphalt", Vector3(-1410.0, 0.07, 34.0), Vector3(76.0, 0.05, 7.0))
	_put("asphalt", Vector3(-1438.0, 0.07, -20.0), Vector3(7.0, 0.05, 124.0))
	_put("asphalt", Vector3(-1382.0, 0.07, -20.0), Vector3(7.0, 0.05, 124.0))
	# Approach road east of the gate joining the highway: same slab
	# height/top as the inside strip (no step or seam at the wall),
	# overlapping both slabs so the exit reads as one asphalt run.
	_put("asphalt", Vector3(-1364.0, 0.07, 0.0), Vector3(20.0, 0.05, 11.0))
	for i in 9: # route dashes + chevrons toward the gate
		_flat("marking", Vector3(-1436.0 + float(i) * 7.0, 0.11, 0.0),
			Vector2(3.2, 0.28))
	for i in 4:
		_flat("marking", Vector3(-1392.0 + float(i) * 5.0, 0.11, 3.4),
			Vector2(2.2, 0.5), 0.6, Color(0.95, 0.78, 0.30))

static func _perimeter() -> void:
	var x0 := PERIMETER.position.x
	var x1 := PERIMETER.position.x + PERIMETER.size.x
	var z0 := PERIMETER.position.y
	var z1 := PERIMETER.position.y + PERIMETER.size.y
	# North / west walls solid; south has the breach; east the gate.
	_wall_run(Vector2(x0, z0), Vector2(x1, z0), [])
	_wall_run(Vector2(x0, z0), Vector2(x0, z1), [])
	_wall_run(Vector2(x0, z1), Vector2(x1, z1),
		[[BREACH_X.x, BREACH_X.y]])
	_wall_run(Vector2(x1, z0), Vector2(x1, z1),
		[[GATE_Z.x, GATE_Z.y]])
	for p in [Vector2(x0 + 2, z0 + 2), Vector2(x1 - 2, z0 + 2),
			Vector2(x0 + 2, z1 - 2), Vector2(x1 - 2, z1 - 2),
			Vector2(x1 - 2, -9.0)]:
		_watchtower(p)
	# Concrete teeth + sandbags outside the gate, corridor kept open.
	for dz in [-8.5, 9.5]:
		_put("concrete", Vector3(-1368.0, 0.55, dz), Vector3(3.4, 1.1, 0.9))
		_collide(-1368.0, dz, 1.75, 0.5, 1.1)
		_put("sandbag", Vector3(-1367.0, 0.55, dz + 2.2),
			Vector3(3.6, 1.1, 1.0))
		_collide(-1367.0, dz + 2.2, 1.85, 0.55, 1.1)

# One datum for the whole perimeter: flat-zone ground is y=0 (apron
# top 0.06), so every panel/post shares the same base/top heights --
# no stepped sections. Panels overlap 0.24 m at joints and are
# clipped exactly to gate/breach edges instead of leaving a wider
# ragged hole (old skip rule made the 10 m gate a 12 m gap).
const FENCE_BASE_Y := -0.12
const FENCE_TOP_Y := 2.70

static func _wall_run(a: Vector2, b: Vector2, gaps: Array) -> void:
	var length := a.distance_to(b)
	var dir := (b - a) / length
	var yaw := atan2(-dir.y, dir.x)
	var a_along := a.x if absf(dir.x) > 0.5 else a.y
	var dir_sign := signf(dir.x) if absf(dir.x) > 0.5 else signf(dir.y)
	# Gaps in run-local t coordinates.
	var gap_t: Array = []
	for g in gaps:
		var t0 := (float(g[0]) - a_along) * dir_sign
		var t1 := (float(g[1]) - a_along) * dir_sign
		gap_t.append([minf(t0, t1), maxf(t0, t1)])
	var t := 2.0
	while t < length - 1.0:
		# Clip this panel's span against the gaps.
		var spans := [[t - 2.0, t + 2.0]]
		for g in gap_t:
			var next_spans: Array = []
			for sp in spans:
				if float(g[1]) <= float(sp[0]) or float(g[0]) >= float(sp[1]):
					next_spans.append(sp)
				else:
					if float(g[0]) > float(sp[0]):
						next_spans.append([sp[0], g[0]])
					if float(g[1]) < float(sp[1]):
						next_spans.append([g[1], sp[1]])
			spans = next_spans
		for sp in spans:
			var span_len := float(sp[1]) - float(sp[0])
			if span_len < 0.35:
				continue
			var tc := (float(sp[0]) + float(sp[1])) * 0.5
			var p := a + dir * tc
			# +0.24 overlap into neighbours hides butt-joint seams;
			# clipped ends at gaps stay flush with the opening.
			var draw_len := span_len + (0.24 if span_len > 3.9 else 0.0)
			_put("fence", Vector3(p.x, (FENCE_BASE_Y + FENCE_TOP_Y) * 0.5, p.y),
				Vector3(draw_len, FENCE_TOP_Y - FENCE_BASE_Y, 0.22), yaw)
			_put("concrete", Vector3(p.x, FENCE_TOP_Y + 0.08, p.y),
				Vector3(draw_len, 0.16, 0.55), yaw, Color(0.62, 0.62, 0.60))
			var post_p := a + dir * float(sp[1])
			_put("post", Vector3(post_p.x, 1.43, post_p.y),
				Vector3(0.28, 3.1, 0.28))
			stats["fence_panels"] = int(stats["fence_panels"]) + 1
			# Clipped gate/breach-end panels collide slightly inside
			# their visual span so a tank threading the opening does
			# not snag the corner circle-vs-box diagonal.
			var half_len := span_len * 0.5 + 0.05 if span_len > 3.9 \
				else maxf(0.2, span_len * 0.5 - 0.25)
			var half_dep := 0.35 if span_len > 3.9 else 0.25
			_collide(p.x, p.y,
				half_len if absf(dir.x) > 0.5 else half_dep,
				half_dep if absf(dir.x) > 0.5 else half_len, 2.8)
		t += 4.0
	stats["fence_base_y"] = FENCE_BASE_Y
	stats["fence_top_y"] = FENCE_TOP_Y
	stats["gate_clear_width"] = GATE_Z.y - GATE_Z.x

static func _watchtower(p: Vector2) -> void:
	stats["towers"] = int(stats["towers"]) + 1
	for sx in [-1.1, 1.1]:
		for sz in [-1.1, 1.1]:
			_put("steel", Vector3(p.x + sx, 2.6, p.y + sz),
				Vector3(0.22, 5.2, 0.22))
	# Stacked with contact at every joint (legs top 5.2 = platform
	# underside, cabin on platform, roof on cabin, beacon on roof);
	# the old offsets left 0.03-0.13 m floating gaps.
	_put("wood", Vector3(p.x, 5.325, p.y), Vector3(3.2, 0.25, 3.2))
	_put("facade", Vector3(p.x, 6.45, p.y), Vector3(2.9, 2.0, 2.9),
		0.0, Color(0.78, 0.80, 0.72))
	for side in [-1.0, 1.0]:
		_put("window", Vector3(p.x, 6.7, p.y + 1.48 * side),
			Vector3(2.2, 0.9, 1.0), 0.0 if side > 0 else PI,
			Color.WHITE, Color(0, 0.25, 0, 1))
	_put("roof", Vector3(p.x, 7.625, p.y), Vector3(3.7, 0.35, 3.7))
	_put("beacon", Vector3(p.x, 7.96, p.y), Vector3(0.32, 0.32, 0.32),
		0.0, Color.WHITE, Color(float(stats["towers"]) * 0.17, 0, 0, 1))
	stats["beacons"] = int(stats["beacons"]) + 1
	_collide(p.x, p.y, 1.7, 1.7, 8.0)

static func _checkpoint() -> void:
	# Booth + canopy north of the corridor, sign, barriers, lamp.
	_building(Vector2(-1378.0, -11.0), 7.0, 5.0, 1, Color(0.82, 0.84, 0.78), 3)
	_put("roof", Vector3(-1374.5, 4.4, 0.0), Vector3(3.0, 0.22, 13.0),
		0.0, Color(0.42, 0.46, 0.44))
	for dz in [-5.9, 5.9]:
		_put("steel", Vector3(-1374.5, 2.2, dz), Vector3(0.3, 4.4, 0.3))
	# Signs on their own posts (the KPP board hung in mid-air and the
	# unit board's second post stood 24 m away across the corridor).
	_put("sign_kpp", Vector3(-1373.2, 3.4, -8.6), Vector3(3.6, 1.1, 1.0),
		PI * 0.5)
	for dz in [-10.2, -7.0]:
		_put("steel", Vector3(-1373.35, 1.95, dz), Vector3(0.18, 3.9, 0.18))
	_put("sign_base", Vector3(-1369.5, 2.6, -11.5), Vector3(6.5, 1.5, 1.0),
		PI * 0.5)
	for dz in [-14.3, -8.7]:
		_put("steel", Vector3(-1369.65, 1.7, dz), Vector3(0.22, 3.4, 0.22))
	_put("lamp", Vector3(-1374.5, 4.15, 0.0), Vector3(0.5, 0.18, 0.5))
	# Boom housing + rest post: the animated barrier (MilitaryBase-
	# Builder) hinged at (-1372, 1.15, -4.4) floated with no support.
	_put("steel", Vector3(-1372.0, 0.55, -4.95), Vector3(0.55, 1.1, 0.55),
		0.0, Color(0.72, 0.30, 0.16))
	_put("concrete", Vector3(-1372.0, 0.12, -4.95), Vector3(0.9, 0.24, 0.9))
	_put("steel", Vector3(-1372.0, 0.55, 6.15), Vector3(0.18, 1.1, 0.18))
	_put("steel", Vector3(-1372.0, 1.12, 6.15), Vector3(0.42, 0.1, 0.3))
	# Stop blocks beside (not in) the corridor, spread in a row --
	# the old loop stacked all five at one point (z-fighting).
	for i in 5:
		_put("concrete", Vector3(-1370.0, 0.28, -9.1 + float(i) * 0.85),
			Vector3(0.8, 0.55, 0.8))
		_put("concrete", Vector3(-1370.0, 0.28, 6.9 + float(i) * 0.85),
			Vector3(0.8, 0.55, 0.8))

static func _barracks_zone() -> void:
	# West/north-west: HQ + modular barracks, low near spawn so the
	# orbiting isometric camera never loses the start area.
	_building(Vector2(-1434.0, -58.0), 20.0, 10.0, 3,
		Color(0.74, 0.72, 0.64), 11)
	_building(Vector2(-1434.0, -42.0), 20.0, 10.0, 2,
		Color(0.68, 0.72, 0.66), 23)
	_building(Vector2(-1436.0, -22.0), 16.0, 10.0, 3,
		Color(0.76, 0.70, 0.60), 37) # HQ
	_building(Vector2(-1436.0, 20.0), 16.0, 9.0, 2,
		Color(0.70, 0.74, 0.68), 41)
	stats["barracks"] = 4
	# Comms mast by HQ (beacon, no extra light).
	_put("steel", Vector3(-1443.0, 7.0, -30.0), Vector3(0.28, 14.0, 0.28))
	_put("steel", Vector3(-1443.0, 11.5, -30.0), Vector3(2.6, 0.18, 0.18))
	_put("beacon", Vector3(-1443.0, 14.2, -30.0), Vector3(0.36, 0.36, 0.36),
		0.0, Color.WHITE, Color(0.61, 0, 0, 1))
	stats["beacons"] = int(stats["beacons"]) + 1

static func _building(c: Vector2, w: float, d: float, floors: int,
		tint: Color, seed_v: int) -> void:
	var h := float(floors) * 2.9
	_put("facade", Vector3(c.x, h * 0.5, c.y), Vector3(w, h, d), 0.0, tint)
	_put("concrete", Vector3(c.x, 0.45, c.y), Vector3(w + 0.3, 0.9, d + 0.3),
		0.0, Color(0.42, 0.42, 0.40))
	_put("roof", Vector3(c.x, h + 0.22, c.y), Vector3(w + 0.7, 0.45, d + 0.7))
	_put("concrete", Vector3(c.x, h - 0.15, c.y), Vector3(w + 0.35, 0.3, d + 0.35),
		0.0, Color(0.80, 0.78, 0.72))
	var cols := maxi(2, int(w / 3.2))
	for side in [-1.0, 1.0]:
		for fl in floors:
			for ci in cols:
				var lx := -w * 0.5 + w * (float(ci) + 0.5) / float(cols)
				if fl == 0 and side > 0.0 and ci == cols / 2:
					continue # entrance bay
				var r := absi(seed_v * 31 + fl * 17 + ci * 7
					+ int(side + 2) * 13) % 100
				var variant := 1 if r < 14 else (2 if r < 34 else 0)
				var emit := 0.5 if variant == 1 else 0.0
				if variant == 1:
					stats["lit_windows"] = int(stats["lit_windows"]) + 1
				_put("window", Vector3(c.x + lx, 1.7 + float(fl) * 2.9,
					c.y + (d * 0.5 + 0.06) * side), Vector3(1.35, 1.5, 1.0),
					0.0 if side > 0 else PI, Color.WHITE,
					Color(float(variant), emit, 0, 1))
				stats["windows"] = int(stats["windows"]) + 1
				if r > 78:
					_put("ac", Vector3(c.x + lx + 0.9,
						1.15 + float(fl) * 2.9, c.y + (d * 0.5 + 0.25) * side),
						Vector3(0.85, 0.6, 0.4))
	# Entrance: door, canopy, steps, lamp, notice board.
	var ez := c.y + d * 0.5
	_put("door", Vector3(c.x, 1.15, ez + 0.07), Vector3(1.5, 2.3, 1.0))
	_put("roof", Vector3(c.x, 2.62, ez + 0.75), Vector3(3.0, 0.16, 1.7))
	_put("concrete", Vector3(c.x, 0.16, ez + 0.9), Vector3(2.6, 0.32, 1.6))
	_put("lamp", Vector3(c.x + 1.3, 2.35, ez + 0.18), Vector3(0.3, 0.2, 0.3))
	_put("notice", Vector3(c.x - 1.8, 1.5, ez + 0.09), Vector3(0.9, 1.1, 1.0))
	for sx in [-1.0, 1.0]:
		_put("steel", Vector3(c.x + sx * (w * 0.5 - 0.3), h * 0.5, ez + 0.18),
			Vector3(0.16, h, 0.16))
	_collide(c.x, c.y, w * 0.5, d * 0.5, h)

static func _parade_ground() -> void:
	var c := Vector2(-1412.0, -14.0)
	_put("parade", Vector3(c.x, 0.09, c.y), Vector3(42.0, 0.07, 24.0))
	for i in 7: # formation lines
		_flat("marking", Vector3(c.x - 18.0 + float(i) * 6.0, 0.14, c.y),
			Vector2(0.16, 20.0))
	for i in 4:
		_flat("marking", Vector3(c.x, 0.14, c.y - 9.0 + float(i) * 6.0),
			Vector2(38.0, 0.16))
	# Tribune + flagpole on the west edge, clear of the spawn view east.
	for s in 3:
		_put("concrete", Vector3(-1431.0 - float(s) * 0.9, 0.3 + float(s) * 0.55,
			-14.0), Vector3(1.6, 0.6 + float(s) * 1.1, 10.0))
	_put("steel", Vector3(-1428.0, 5.0, -14.0), Vector3(0.16, 10.0, 0.16))
	var cols := [Color(0.95, 0.96, 0.98), Color(0.12, 0.30, 0.72),
		Color(0.82, 0.16, 0.16)]
	for i in 3:
		_put("cloth", Vector3(-1426.6, 9.35 - float(i) * 0.52, -14.0),
			Vector3(2.7, 0.5, 0.07), 0.0, cols[i])
	# Cracks + wetness puddles (dark, low roughness via puddle kind).
	for i in 10:
		var px := -1428.0 + float((i * 37) % 34)
		var pz := -24.0 + float((i * 23) % 20)
		_flat("scorch", Vector3(px, 0.145, pz), Vector2(2.6, 0.22),
			float(i) * 0.7, Color(0.25, 0.25, 0.24, 0.55))
	for p in [Vector2(-1422, -20), Vector2(-1404, -6), Vector2(-1416, 2),
			Vector2(-1396, -18)]:
		_flat("puddle", Vector3(p.x, 0.15, p.y), Vector2(4.6, 2.8),
			float(int(p.x) % 5) * 0.4)

static func _tent_town() -> void:
	# South rows of frame tents with tambours, stoves, camo nets.
	for row in 2:
		for i in 4:
			var c := Vector2(-1422.0 + float(i) * 11.0, 24.0 + float(row) * 11.0)
			_tent(c, row * 4 + i)
	stats["tents"] = 8

static func _tent(c: Vector2, seed_v: int) -> void:
	var tint := Color(0.42, 0.48, 0.34) if seed_v % 2 == 0 \
		else Color(0.36, 0.42, 0.30)
	_put("tent", Vector3(c.x, 1.05, c.y), Vector3(7.0, 2.1, 4.6), 0.0, tint)
	for side in [-1.0, 1.0]:
		var b := Basis(Vector3.RIGHT, side * 0.62).scaled(
			Vector3(7.4, 0.14, 3.1))
		_put_basis("tent", Vector3(c.x, 2.72, c.y + side * 1.18), b,
			tint.darkened(0.12))
	_put("tent", Vector3(c.x + 4.1, 0.95, c.y), Vector3(1.6, 1.9, 2.2),
		0.0, tint.darkened(0.08)) # tambour
	_put("door", Vector3(c.x + 4.95, 0.95, c.y), Vector3(1.1, 1.8, 1.0),
		PI * 0.5)
	_put("steel", Vector3(c.x - 2.2, 3.5, c.y), Vector3(0.22, 1.7, 0.22))
	var net := Basis(Vector3.UP, 0.3) * Basis(Vector3.RIGHT, 0.18)
	_put_basis("net", Vector3(c.x - 5.2, 1.5, c.y + 2.8),
		net.scaled(Vector3(4.2, 2.4, 1.0)))
	for i in 3:
		_crate(Vector2(c.x - 3.4 + float(i) * 1.15, c.y + 3.1), 0.0)
	_put("barrel", Vector3(c.x + 3.2, 0.5, c.y - 3.0), Vector3(0.62, 1.0, 0.62),
		0.0, Color(0.30, 0.38, 0.24))
	_collide(c.x, c.y, 3.6, 2.4, 3.2)

static func _repair_park(root: Node3D) -> void:
	# North-east hangars + repair pad + ramps, crane, caponiers.
	_hangar(Vector2(-1402.0, -64.0), 26.0, 14.0)
	_hangar(Vector2(-1402.0, -46.0), 26.0, 14.0)
	stats["hangars"] = 2
	# Inspection ramps / estakada near the repair pad.
	for i in 2:
		var cx := -1386.0
		var cz := -30.0 + float(i) * 9.0
		_put("concrete", Vector3(cx, 0.55, cz), Vector3(9.0, 1.1, 3.4))
		for dz in [-1.5, 1.5]:
			_put("steel", Vector3(cx, 1.35, cz + dz), Vector3(9.0, 0.16, 0.16))
		_collide(cx, cz, 4.6, 1.8, 1.4)
	# Gantry crane over the pad.
	for sx in [-6.0, 6.0]:
		_put("steel", Vector3(REPAIR_PAD_POS.x + sx, 3.4, REPAIR_PAD_POS.z),
			Vector3(0.4, 6.8, 0.4), 0.0, Color(0.72, 0.55, 0.18))
	_put("steel", Vector3(REPAIR_PAD_POS.x, 6.9, REPAIR_PAD_POS.z),
		Vector3(13.0, 0.55, 0.55), 0.0, Color(0.72, 0.55, 0.18))
	_put("steel", Vector3(REPAIR_PAD_POS.x + 1.5, 5.2, REPAIR_PAD_POS.z),
		Vector3(0.08, 3.0, 0.08))
	_put("concrete", Vector3(REPAIR_PAD_POS.x + 1.5, 3.6, REPAIR_PAD_POS.z),
		Vector3(0.7, 0.5, 0.7), 0.0, Color(0.30, 0.30, 0.32))
	# Sandbag caponiers east of parade, route z=0 untouched.
	for cz in [-16.0, 14.0]:
		_put("sandbag", Vector3(-1384.0, 0.65, cz - 3.4), Vector3(8.0, 1.3, 1.1))
		_put("sandbag", Vector3(-1384.0, 0.65, cz + 3.4), Vector3(8.0, 1.3, 1.1))
		_put("sandbag", Vector3(-1380.4, 0.65, cz), Vector3(1.1, 1.3, 7.8))
		_collide(-1384.0, cz - 3.4, 4.1, 0.6, 1.3)
		_collide(-1384.0, cz + 3.4, 4.1, 0.6, 1.3)
		_collide(-1380.4, cz, 0.6, 4.0, 1.3)
	# Parked original GLB vehicles only (no procedural vehicles).
	var tigr: Dictionary = TigrBuilder.build("commander")
	var tigr_root: Node3D = tigr["root"]
	tigr_root.position = Vector3(-1384.0, 0.0, -16.0)
	tigr_root.rotation.y = -PI * 0.5
	root.add_child(tigr_root)
	_collide(-1384.0, -16.0, 2.6, 1.5, 2.2)
	var ural: Dictionary = Ural4320Builder.build()
	var ural_root: Node3D = ural["root"]
	ural_root.position = Vector3(-1418.0, 0.0, -34.0)
	ural_root.rotation.y = PI * 0.5
	root.add_child(ural_root)
	_collide(-1418.0, -34.0, 4.2, 1.6, 3.0)
	for i in 6:
		_crate(Vector2(-1398.0 + float(i % 3) * 1.2,
			-35.5 + float(i / 3) * 1.2), float(i) * 0.2)
	for i in 4:
		_put("tire", Vector3(-1389.0, 0.35 + float(i) * 0.55, -19.0),
			Vector3(0.95, 0.5, 0.95))

static func _hangar(c: Vector2, w: float, d: float) -> void:
	var h := 6.4
	_put("hangar", Vector3(c.x, h * 0.5, c.y), Vector3(w, h, d))
	for side in [-1.0, 1.0]:
		var b := Basis(Vector3.RIGHT, side * 0.30).scaled(
			Vector3(w + 0.8, 0.22, d * 0.58))
		_put_basis("roof", Vector3(c.x, h + 0.85, c.y + side * d * 0.24), b,
			Color(0.46, 0.48, 0.46))
	for i in 3: # swing gates on the south face
		var gx := c.x - w * 0.32 + float(i) * w * 0.32
		_put("gate", Vector3(gx, 2.3, c.y + d * 0.5 + 0.08),
			Vector3(6.4, 4.6, 1.0))
		_put("lamp", Vector3(gx, 5.1, c.y + d * 0.5 + 0.25),
			Vector3(0.4, 0.22, 0.4))
	for i in 6: # window strip
		_put("window", Vector3(c.x - w * 0.42 + float(i) * w * 0.17,
			5.5, c.y + d * 0.5 + 0.07), Vector3(1.6, 0.9, 1.0),
			0.0, Color.WHITE, Color(0, 0.18, 0, 1))
		stats["windows"] = int(stats["windows"]) + 1
	_collide(c.x, c.y, w * 0.5, d * 0.5, h)

static func _fuel_and_storage() -> void:
	# North-west fuel compound: bund, horizontal tanks, fire shield.
	var c := Vector2(-1432.0, -72.0)
	_put("concrete", Vector3(c.x, 0.5, c.y - 5.4), Vector3(24.0, 1.0, 0.7))
	_put("concrete", Vector3(c.x, 0.5, c.y + 5.4), Vector3(24.0, 1.0, 0.7))
	_put("concrete", Vector3(c.x - 12.0, 0.5, c.y), Vector3(0.7, 1.0, 11.5))
	_put("concrete", Vector3(c.x + 12.0, 0.5, c.y), Vector3(0.7, 1.0, 11.5))
	for i in 3:
		var tx := c.x - 7.5 + float(i) * 7.5
		var b := Basis(Vector3.FORWARD, PI * 0.5).scaled(
			Vector3(2.6, 6.4, 2.6))
		_put_basis("tank", Vector3(tx, 1.75, c.y), b,
			Color(0.62, 0.64, 0.60) if i != 1 else Color(0.52, 0.56, 0.48))
		_put("concrete", Vector3(tx, 0.35, c.y), Vector3(5.6, 0.7, 2.2))
		stats["fuel_tanks"] = int(stats["fuel_tanks"]) + 1
	_collide(c.x, c.y, 12.2, 5.6, 3.2)
	_put("sign_fuel", Vector3(c.x + 8.0, 2.0, c.y + 6.2),
		Vector3(5.2, 1.2, 1.0))
	_put("fire_shield", Vector3(c.x - 9.0, 1.1, c.y + 6.4),
		Vector3(2.2, 2.0, 0.14))
	for i in 5:
		_put("barrel", Vector3(c.x - 6.0 + float(i) * 0.85, 0.5, c.y + 6.6),
			Vector3(0.62, 1.0, 0.62), 0.0, Color(0.62, 0.22, 0.16))
	# South-east warehouses + containers.
	_hangar(Vector2(-1388.0, 30.0), 20.0, 11.0)
	stats["hangars"] = int(stats["hangars"]) + 1
	var cont_cols := [Color(0.30, 0.42, 0.30), Color(0.48, 0.34, 0.22),
		Color(0.28, 0.36, 0.48), Color(0.52, 0.48, 0.40)]
	for i in 6:
		var cx := -1404.0 + float(i % 3) * 7.0
		var cz := 14.5 + float(i / 3) * 3.4
		_put("container", Vector3(cx, 1.3, cz), Vector3(6.1, 2.6, 2.5),
			0.0, cont_cols[i % 4])
		stats["containers"] = int(stats["containers"]) + 1
		_collide(cx, cz, 3.1, 1.3, 2.6)
	_put("container", Vector3(-1397.0, 3.9, 14.5), Vector3(6.1, 2.6, 2.5),
		0.0, cont_cols[1])
	stats["containers"] = int(stats["containers"]) + 1

static func _crate(p: Vector2, yaw: float) -> void:
	_put("crate", Vector3(p.x, 0.45, p.y), Vector3(0.95, 0.9, 0.95), yaw)
	stats["crates"] = int(stats["crates"]) + 1

static func _apocalypse() -> void:
	# Breach in the south wall: fallen panels, rubble, scorch, tracks
	# leading in, barricade behind it, loot crates, blinking beacons.
	var bx := (BREACH_X.x + BREACH_X.y) * 0.5
	var bz := PERIMETER.position.y + PERIMETER.size.y
	for i in 3:
		var b := Basis(Vector3.UP, 0.4 + float(i) * 0.5) \
			* Basis(Vector3.RIGHT, 1.25)
		_put_basis("fence", Vector3(bx - 2.4 + float(i) * 2.4, 0.35,
			bz - 1.6 - float(i) * 0.7), b.scaled(Vector3(4.0, 2.7, 0.22)))
	for i in 12:
		_put("rubble", Vector3(bx - 4.0 + float((i * 29) % 80) * 0.1,
			0.28, bz - 1.0 - float((i * 17) % 40) * 0.1),
			Vector3(0.9, 0.55, 0.8), float(i) * 0.6,
			Color(0.52, 0.50, 0.46))
	_flat("scorch", Vector3(bx, 0.16, bz - 4.5), Vector2(11.0, 7.0), 0.3,
		Color(0.16, 0.15, 0.14, 0.72))
	for i in 7: # track marks from breach toward parade/tents
		_flat("track", Vector3(bx + float(i) * 1.1, 0.17,
			bz - 6.0 - float(i) * 3.4), Vector2(2.6, 3.6), 0.16)
	_put("sandbag", Vector3(bx, 0.65, bz - 11.0), Vector3(9.0, 1.3, 1.1))
	_collide(bx, bz - 11.0, 4.6, 0.6, 1.3)
	for dz in [-8.0, 8.0]: # jersey barricades flanking the gate route
		_put("concrete", Vector3(-1386.0, 0.55, dz), Vector3(3.6, 1.1, 0.9),
			0.25)
		_collide(-1386.0, dz, 1.85, 0.55, 1.1)
	for i in 5:
		_crate(Vector2(-1399.0 + float(i % 3) * 1.15,
			8.5 + float(i / 3) * 1.15), float(i) * 0.3)
	_put("lamp", Vector3(-1398.0, 1.25, 9.0), Vector3(0.34, 0.24, 0.34))
	for p in [Vector2(bx - 5.0, bz - 2.0), Vector2(-1374.0, -6.5),
			Vector2(-1394.0, -38.0)]:
		_put("steel", Vector3(p.x, 1.1, p.y), Vector3(0.16, 2.2, 0.16))
		_put("beacon", Vector3(p.x, 2.35, p.y), Vector3(0.34, 0.34, 0.34),
			0.0, Color.WHITE, Color(absf(p.x) * 0.01, 0, 0, 1))
		stats["beacons"] = int(stats["beacons"]) + 1
	# Helipad slab (Mi-24 parks here, model cloned by Mi24Helicopter).
	_put("helipad", Vector3(HELIPAD_POS.x, 0.10, HELIPAD_POS.z),
		Vector3(14.0, 0.16, 14.0))

static func _lived_put(kind: String, pos: Vector3, scl: Vector3,
		yaw: float = 0.0, tint: Color = Color.WHITE,
		custom: Color = Color(0, 0, 0, 1)) -> void:
	_put(kind, pos, scl, yaw, tint, custom)
	stats["lived"] = int(stats["lived"]) + 1

static func _lived_in() -> void:
	# "Lived-in, recently held/abandoned" layer. Reuses existing
	# MultiMesh kinds (0 extra draw calls) + one smoke kind. All
	# clusters stay low and outside the spawn->gate corridor
	# (|z| < 6.5 for x > -1425) so start view and tank route stay
	# clear; route_width stays the full 10 m gate corridor.
	_lived_barracks()
	_lived_tents()
	_lived_repair()
	_lived_defense()
	_lived_dusk()

static func _bench(p: Vector2, yaw: float) -> void:
	_lived_put("wood", Vector3(p.x, 0.48, p.y), Vector3(2.0, 0.12, 0.5), yaw)
	_lived_put("wood", Vector3(p.x, 0.85, p.y - 0.28), Vector3(2.0, 0.5, 0.1), yaw)
	for sx in [-0.85, 0.85]:
		_lived_put("steel", Vector3(p.x + sx, 0.24, p.y), Vector3(0.12, 0.48, 0.45), yaw)
	stats["benches"] = int(stats["benches"]) + 1

static func _generator(p: Vector2, yaw: float) -> void:
	_lived_put("steel", Vector3(p.x, 0.55, p.y), Vector3(1.7, 1.1, 0.95), yaw,
		Color(0.36, 0.42, 0.30))
	_lived_put("concrete", Vector3(p.x, 0.08, p.y), Vector3(2.0, 0.16, 1.3), yaw)
	_lived_put("steel", Vector3(p.x + 0.6, 1.35, p.y), Vector3(0.14, 0.6, 0.14), yaw)
	for i in 4: # light exhaust smoke, emission-free alpha puffs
		_lived_put("smoke", Vector3(p.x + 0.6 + float(i) * 0.35,
			1.9 + float(i) * 0.55, p.y + float(i) * 0.18),
			Vector3(0.8 + float(i) * 0.45, 0.8 + float(i) * 0.45, 1.0),
			float(i) * 0.8, Color(0.55, 0.56, 0.58, 0.30 - float(i) * 0.05),
			Color(float(i) * 0.23 + p.x * 0.01, 0, 0, 1))
		stats["smoke"] = int(stats["smoke"]) + 1
	stats["generators"] = int(stats["generators"]) + 1

static func _hedgehog(p: Vector2, yaw: float) -> void:
	for a in [0.7, -0.7, 0.0]:
		var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, a)
		_put_basis("steel", Vector3(p.x, 0.75, p.y),
			b.scaled(Vector3(0.22, 2.2, 0.22)), Color(0.30, 0.30, 0.28))
		stats["lived"] = int(stats["lived"]) + 1
	_collide(p.x, p.y, 0.9, 0.9, 1.5)
	stats["hedgehogs"] = int(stats["hedgehogs"]) + 1

static func _lived_barracks() -> void:
	# Entrances of barracks/HQ/checkpoint: benches, urns, crates,
	# wall cables/ducts, antennas, extra AC, signposts, evacuation
	# traces (crate trails, dropped bundles, paper scraps).
	var blocks := [[-1434.0, -58.0, 20.0, 10.0, 3], [-1434.0, -42.0, 20.0, 10.0, 2],
		[-1436.0, -22.0, 16.0, 10.0, 3], [-1436.0, 20.0, 16.0, 9.0, 2],
		[-1378.0, -11.0, 7.0, 5.0, 1]]
	for bi in blocks.size():
		var b: Array = blocks[bi]
		var cx := float(b[0]); var cz := float(b[1])
		var w := float(b[2]); var d := float(b[3]); var fl := int(b[4])
		var ez := cz + d * 0.5
		_bench(Vector2(cx - 3.4, ez + 1.7), 0.0)
		_bench(Vector2(cx + 3.6, ez + 1.7), 0.06)
		for sx in [-1.6, 1.7]: # urns by the door
			_lived_put("barrel", Vector3(cx + sx, 0.38, ez + 1.2),
				Vector3(0.45, 0.76, 0.45), 0.0, Color(0.24, 0.30, 0.22))
		for i in 3: # crates + dropped bundle: hasty evacuation
			_lived_put("crate", Vector3(cx - w * 0.32 + float(i) * 1.15,
				0.45, ez + 1.5), Vector3(0.95, 0.9, 0.95), float(i) * 0.35)
			stats["crates"] = int(stats["crates"]) + 1
		_lived_put("cloth", Vector3(cx + 1.2, 0.32, ez + 2.6),
			Vector3(0.9, 0.6, 0.7), 0.5, Color(0.40, 0.46, 0.32))
		for i in 5: # paper scraps on the apron
			_flat("marking", Vector3(cx - 2.0 + float(i) * 1.1, 0.13,
				ez + 2.2 + float(i % 2) * 0.9), Vector2(0.42, 0.3),
				float(i) * 0.9, Color(0.88, 0.87, 0.80))
			stats["lived"] = int(stats["lived"]) + 1
		# Cable duct along south wall + vertical drops.
		_lived_put("steel", Vector3(cx, 2.55, ez + 0.14),
			Vector3(w * 0.9, 0.14, 0.14), 0.0, Color(0.22, 0.22, 0.20))
		for i in 4:
			_lived_put("steel", Vector3(cx - w * 0.36 + float(i) * w * 0.24,
				1.3, ez + 0.14), Vector3(0.12, 2.5, 0.12), 0.0,
				Color(0.22, 0.22, 0.20))
		# Roof antennas + extra AC units (uneven, lived-in).
		var roof_y := float(fl) * 2.9 + 0.45
		for i in 2:
			var ax := cx - w * 0.3 + float(i) * w * 0.55
			_lived_put("steel", Vector3(ax, roof_y + 1.1, cz),
				Vector3(0.1, 2.2, 0.1))
			_lived_put("steel", Vector3(ax, roof_y + 1.9, cz),
				Vector3(1.1, 0.08, 0.08))
		for i in 3:
			_lived_put("ac", Vector3(cx - w * 0.3 + float(i) * w * 0.3,
				1.15 + float((bi + i) % fl) * 2.9, ez + 0.28),
				Vector3(0.85, 0.6, 0.4))
		# Direction signpost at each entrance.
		_lived_put("steel", Vector3(cx + w * 0.42, 1.1, ez + 2.4),
			Vector3(0.12, 2.2, 0.12))
		_lived_put("notice", Vector3(cx + w * 0.42, 1.85, ez + 2.47),
			Vector3(1.15, 0.55, 1.0))

static func _lived_tents() -> void:
	# Tent town: tarp walkways between rows, woodpiles, generators
	# with smoke, canisters, bundles, field crates.
	for i in 3: # tarp canopies between neighbouring tents
		var tx := -1416.5 + float(i) * 11.0
		for rz in [24.0, 35.0]:
			var b := Basis(Vector3.RIGHT, 0.16).scaled(Vector3(4.6, 0.1, 3.4))
			_put_basis("tent", Vector3(tx, 2.35, rz), b, Color(0.38, 0.44, 0.30))
			stats["lived"] = int(stats["lived"]) + 1
			for sx in [-2.0, 2.0]:
				_lived_put("steel", Vector3(tx + sx, 1.1, rz + 1.5),
					Vector3(0.1, 2.2, 0.1))
	for p in [Vector2(-1427.0, 29.5), Vector2(-1405.0, 29.5),
			Vector2(-1416.0, 40.5)]: # woodpiles by stove tents
		for r in 3:
			for i in 4:
				_lived_put("wood", Vector3(p.x + float(i) * 0.55,
					0.25 + float(r) * 0.42, p.y), Vector3(0.5, 0.4, 1.6),
					0.05 * float(i), Color(0.50, 0.38, 0.24))
	_generator(Vector2(-1430.0, 20.0), 0.2)
	_generator(Vector2(-1392.0, 40.0), -0.3)
	for i in 10: # canisters + bundles + field crates along rows
		var px := -1426.0 + float(i) * 4.3
		var pz := 20.6 if i % 2 == 0 else 38.8
		_lived_put("barrel", Vector3(px, 0.32, pz), Vector3(0.42, 0.64, 0.42),
			0.0, Color(0.34, 0.40, 0.24) if i % 3 else Color(0.55, 0.30, 0.18))
		_lived_put("cloth", Vector3(px + 0.8, 0.3, pz + 0.5),
			Vector3(0.85, 0.55, 0.65), float(i) * 0.4, Color(0.42, 0.47, 0.33))
		if i % 2 == 0:
			_lived_put("crate", Vector3(px - 0.9, 0.45, pz),
				Vector3(0.95, 0.9, 0.95), float(i) * 0.25)
			stats["crates"] = int(stats["crates"]) + 1

static func _lived_repair() -> void:
	# Repair park: tire/track stacks, pallets, shelving, barrels,
	# hoses, oil stains and repair traces by ramps and hangars.
	for p in [Vector2(-1390.0, -38.0), Vector2(-1414.0, -38.0),
			Vector2(-1382.0, -34.0)]: # tire stacks
		for i in 4:
			_lived_put("tire", Vector3(p.x, 0.35 + float(i) * 0.55, p.y),
				Vector3(0.95, 0.5, 0.95))
	for i in 8: # track-link rows by the south hangar wall
		_lived_put("steel", Vector3(-1412.0 + float(i) * 1.05, 0.22, -38.2),
			Vector3(0.95, 0.42, 0.6), 0.03 * float(i), Color(0.26, 0.26, 0.24))
	for p in [Vector2(-1396.0, -36.0), Vector2(-1384.0, -40.0),
			Vector2(-1408.0, -55.0)]: # pallets with crates
		_lived_put("wood", Vector3(p.x, 0.14, p.y), Vector3(2.4, 0.24, 1.8),
			0.1, Color(0.55, 0.43, 0.28))
		for i in 2:
			_lived_put("crate", Vector3(p.x - 0.6 + float(i) * 1.2, 0.72, p.y),
				Vector3(0.95, 0.9, 0.95), float(i) * 0.3)
			stats["crates"] = int(stats["crates"]) + 1
	for sx in [-1416.0, -1388.0]: # shelving against hangar walls
		for i in 3:
			_lived_put("steel", Vector3(sx, 0.5 + float(i) * 0.85, -56.6),
				Vector3(4.2, 0.12, 0.9), 0.0, Color(0.40, 0.42, 0.40))
		for i in 4:
			_lived_put("crate", Vector3(sx - 1.6 + float(i) * 1.05, 1.85, -56.6),
				Vector3(0.8, 0.75, 0.8), float(i) * 0.2)
			stats["crates"] = int(stats["crates"]) + 1
	for i in 7: # barrels, some tipped
		var tip := i == 5
		var b := Basis(Vector3.RIGHT, PI * 0.5) if tip else Basis.IDENTITY
		_put_basis("barrel", Vector3(-1380.0 + float(i) * 0.85,
			0.32 if tip else 0.5, -44.0), b.scaled(Vector3(0.62, 1.0, 0.62)),
			Color(0.32, 0.38, 0.26) if i % 2 else Color(0.50, 0.34, 0.20))
		stats["lived"] = int(stats["lived"]) + 1
	for i in 6: # hose arcs (flat track-texture segments)
		_flat("track", Vector3(-1392.0 + float(i) * 1.5, 0.16,
			-31.5 + sin(float(i) * 0.9) * 1.2), Vector2(1.7, 0.5),
			0.5 + float(i) * 0.25, Color(0.18, 0.18, 0.17))
		stats["lived"] = int(stats["lived"]) + 1
	for p in [Vector2(-1386, -27), Vector2(-1394, -22), Vector2(-1402, -38),
			Vector2(-1386, -18), Vector2(-1410, -56)]: # oil stains
		_flat("puddle", Vector3(p.x, 0.155, p.y), Vector2(3.4, 2.2),
			float(int(p.x) % 4) * 0.5, Color(0.10, 0.10, 0.11))
		stats["lived"] = int(stats["lived"]) + 1
	_generator(Vector2(-1378.0, -52.0), 0.0)

static func _lived_defense() -> void:
	# Defence line + breach: sandbag arcs, hedgehogs, road barriers,
	# barbed wire, shields, abandoned loot, extra track marks.
	# Gate corridor |z|<6.5 stays fully open (route_width = 10 m).
	var bx := (BREACH_X.x + BREACH_X.y) * 0.5
	var bz := PERIMETER.position.y + PERIMETER.size.y
	for i in 5: # second sandbag arc inside the breach
		var a := -0.7 + float(i) * 0.35
		var px := bx + sin(a) * 13.0
		var pz := bz - 13.0 - cos(a) * 2.5
		_lived_put("sandbag", Vector3(px, 0.6, pz), Vector3(4.4, 1.2, 1.05), a)
		_collide(px, pz, 2.3, 0.6, 1.2)
		stats["sandbag_line"] = int(stats["sandbag_line"]) + 1
	for p in [Vector2(bx - 6.5, bz - 7.0), Vector2(bx + 6.5, bz - 7.0),
			Vector2(-1366.0, -9.0), Vector2(-1366.0, 10.0),
			Vector2(-1380.0, -8.5), Vector2(-1380.0, 9.5)]:
		_hedgehog(p, float(int(p.x) % 3) * 0.4)
	for p in [Vector2(-1376.0, -8.0), Vector2(-1376.0, 9.0),
			Vector2(bx - 9.0, bz - 10.0), Vector2(bx + 9.0, bz - 10.0)]:
		_lived_put("concrete", Vector3(p.x, 0.55, p.y), Vector3(3.2, 1.1, 0.85),
			0.3, Color(0.72, 0.70, 0.66))
		_lived_put("cloth", Vector3(p.x, 0.95, p.y), Vector3(3.25, 0.28, 0.9),
			0.3, Color(0.85, 0.42, 0.14))
		_collide(p.x, p.y, 1.7, 0.55, 1.1)
	for i in 6: # barbed wire coils (dark net quads on posts)
		var px := bx - 10.0 + float(i) * 4.0
		_lived_put("steel", Vector3(px, 0.55, bz - 5.5), Vector3(0.1, 1.1, 0.1))
		var nb := Basis(Vector3.UP, 0.2) * Basis(Vector3.RIGHT, 0.5)
		_put_basis("net", Vector3(px + 1.6, 0.75, bz - 5.5),
			nb.scaled(Vector3(3.4, 1.1, 1.0)), Color(0.20, 0.20, 0.19, 0.9))
		stats["lived"] = int(stats["lived"]) + 1
	for p in [Vector2(bx - 4.5, bz - 12.5), Vector2(bx + 4.5, bz - 12.5),
			Vector2(-1373.0, -7.5), Vector2(-1373.0, 8.5)]: # shields
		_lived_put("steel", Vector3(p.x, 0.85, p.y), Vector3(2.4, 1.7, 0.14),
			0.15, Color(0.38, 0.42, 0.34))
		_collide(p.x, p.y, 1.25, 0.35, 1.7)
	for i in 6: # abandoned loot by the breach barricade
		_lived_put("crate", Vector3(bx - 3.0 + float(i % 3) * 1.2, 0.45,
			bz - 14.5 + float(i / 3) * 1.2), Vector3(0.95, 0.9, 0.95),
			float(i) * 0.4)
		stats["crates"] = int(stats["crates"]) + 1
	_lived_put("cloth", Vector3(bx + 2.8, 0.3, bz - 14.0),
		Vector3(1.0, 0.55, 0.75), 0.7, Color(0.44, 0.48, 0.34))
	for i in 6: # more track marks, breach -> tent town
		_flat("track", Vector3(bx - 2.0 + float(i) * 0.8, 0.165,
			bz - 16.0 - float(i) * 3.0), Vector2(2.6, 3.4), -0.12)
		stats["lived"] = int(stats["lived"]) + 1

static func _lived_dusk() -> void:
	# Uneven dusk life: duty-room / checkpoint / repair-box windows
	# with varied emission, portable lamps and beacons (emission
	# only, no new OmniLight), generator smoke is in _generator.
	var duty := [[-1374.4, 1.8, -11.0, 0.95], [-1374.4, 1.8, -13.2, 0.55],
		[-1427.9, 1.8, -22.0, 0.8], [-1427.9, 4.7, -25.2, 0.4],
		[-1427.9, 7.6, -19.0, 0.65], [-1423.9, 1.8, -58.0, 0.5],
		[-1423.9, 4.7, -42.0, 0.75]]
	for wpos in duty: # east faces, uneven brightness
		_lived_put("window", Vector3(float(wpos[0]), float(wpos[1]),
			float(wpos[2])), Vector3(1.35, 1.5, 1.0), PI * 0.5, Color.WHITE,
			Color(1.0, float(wpos[3]), 0, 1))
		stats["windows"] = int(stats["windows"]) + 1
		stats["lit_windows"] = int(stats["lit_windows"]) + 1
	for i in 4: # repair box windows, one flickering-bright
		_lived_put("window", Vector3(-1410.0 + float(i) * 5.5, 5.5, -38.9),
			Vector3(1.6, 0.9, 1.0), 0.0, Color.WHITE,
			Color(1.0, 0.9 if i == 1 else 0.35, 0, 1))
		stats["windows"] = int(stats["windows"]) + 1
		stats["lit_windows"] = int(stats["lit_windows"]) + 1
	for p in [Vector2(-1376.0, -7.0), Vector2(-1398.0, 9.0),
			Vector2(-1417.0, 27.0), Vector2(-1388.0, -36.0),
			Vector2(-1428.0, -16.0)]: # portable tripod lamps
		_lived_put("steel", Vector3(p.x, 0.9, p.y), Vector3(0.12, 1.8, 0.12))
		_lived_put("lamp", Vector3(p.x, 1.95, p.y), Vector3(0.42, 0.3, 0.42))
	for p in [Vector2(-1430.0, 20.0), Vector2(-1392.0, 40.0)]:
		_lived_put("beacon", Vector3(p.x, 1.45, p.y), Vector3(0.26, 0.26, 0.26),
			0.0, Color.WHITE, Color(absf(p.x) * 0.013, 0, 0, 1))
		stats["beacons"] = int(stats["beacons"]) + 1


static func _mat(col: Color, rough: float = 0.88,
		metal: float = 0.04, emission: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	m.vertex_color_use_as_albedo = true
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = emission
	return m

static func _tex_mat(key: String, rough: float = 0.86) -> StandardMaterial3D:
	var m := ProceduralTextures.make_material(key, Color.WHITE, rough)
	m.vertex_color_use_as_albedo = true
	return m

static func _shader_mat(code: String, tex_key: String = "") -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = code
	var m := ShaderMaterial.new()
	m.shader = sh
	if tex_key != "":
		m.set_shader_parameter("atlas", ProceduralTextures.get_texture(tex_key))
	return m

static func _finish(root: Node3D) -> void:
	# kind -> [mesh_type, material, visibility_end, cast_shadow]
	var defs := {
		"apron": ["box", _tex_mat("panel_concrete", 0.95), 0.0, false],
		"asphalt": ["box", _tex_mat("asphalt", 0.9), 0.0, false],
		"parade": ["box", _tex_mat("parade_ground", 0.85), 0.0, false],
		"helipad": ["box", _tex_mat("helipad_pad", 0.85), 0.0, false],
		"fence": ["box", _tex_mat("po2_fence", 0.9), 320.0, true],
		"facade": ["box", _tex_mat("panel_facade", 0.88), 340.0, true],
		"hangar": ["box", _tex_mat("corrugated_metal", 0.62), 340.0, true],
		"tent": ["box", _tex_mat("ural_tarp", 0.94), 260.0, true],
		"sandbag": ["box", _tex_mat("sandbag_wall", 0.95), 240.0, true],
		"crate": ["box", _tex_mat("wood_log", 0.9), 170.0, false],
		"gate": ["quad", _tex_mat("garage_door", 0.6), 300.0, false],
		"door": ["quad", _tex_mat("door_tex", 0.8), 220.0, false],
		"notice": ["quad", _tex_mat("notice_tex", 0.85), 150.0, false],
		"sign_kpp": ["quad", _tex_mat("sign_kpp", 0.6), 260.0, false],
		"sign_base": ["quad", _tex_mat("sign_base_unit", 0.6), 260.0, false],
		"sign_fuel": ["quad", _tex_mat("sign_fuel", 0.6), 220.0, false],
		"net": ["quad", _mat(Color(0.30, 0.38, 0.26, 0.82), 0.95), 180.0, false],
		"window": ["quad", _shader_mat(WINDOW_SHADER, "window_atlas"), 320.0, false],
		"beacon": ["sphere", _shader_mat(BEACON_SHADER), 320.0, false],
		"concrete": ["box", _mat(Color(0.66, 0.66, 0.63), 0.92), 300.0, true],
		"steel": ["box", _mat(Color(0.34, 0.37, 0.36), 0.58, 0.4), 300.0, false],
		"wood": ["box", _mat(Color(0.45, 0.34, 0.22), 0.9), 240.0, true],
		"roof": ["box", _mat(Color(0.38, 0.40, 0.38), 0.85), 340.0, true],
		"post": ["box", _mat(Color(0.55, 0.55, 0.52), 0.9), 300.0, false],
		"ac": ["box", _mat(Color(0.82, 0.84, 0.85), 0.7), 200.0, false],
		"lamp": ["box", _mat(Color(1.0, 0.86, 0.55), 0.4, 0.0, 1.6), 260.0, false],
		"cloth": ["box", _mat(Color.WHITE, 0.85), 300.0, false],
		"container": ["box", _tex_mat("corrugated_metal", 0.66), 300.0, true],
		"tank": ["cyl", _mat(Color.WHITE, 0.5, 0.45), 300.0, true],
		"barrel": ["cyl", _mat(Color.WHITE, 0.62, 0.3), 180.0, false],
		"tire": ["cyl", _mat(Color(0.12, 0.12, 0.13), 0.95), 170.0, false],
		"rubble": ["box", _mat(Color.WHITE, 0.96), 200.0, false],
		"fire_shield": ["box", _mat(Color(0.72, 0.18, 0.14), 0.7), 200.0, false],
		"marking": ["quad", _mat(Color(0.72, 0.70, 0.62), 0.85), 260.0, false],
		"scorch": ["quad", _mat(Color.WHITE, 0.97), 240.0, false],
		"track": ["quad", _tex_mat("track_mark", 0.97), 220.0, false],
		"puddle": ["quad", _mat(Color(0.16, 0.20, 0.26), 0.12, 0.25), 240.0, false],
		"smoke": ["quad", _shader_mat(SMOKE_SHADER), 200.0, false],
	}
	var draw_calls := 0
	var instances := 0
	for kind in defs:
		var list: Array = _xf.get(kind, [])
		if list.is_empty():
			continue
		var spec: Array = defs[kind]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		match String(spec[0]):
			"quad":
				var q := QuadMesh.new()
				q.size = Vector2.ONE
				mm.mesh = q
			"cyl":
				var cy := CylinderMesh.new()
				cy.top_radius = 0.5
				cy.bottom_radius = 0.5
				cy.height = 1.0
				cy.radial_segments = 14
				mm.mesh = cy
			"sphere":
				var sp := SphereMesh.new()
				sp.radius = 0.5
				sp.height = 1.0
				sp.radial_segments = 10
				sp.rings = 6
				mm.mesh = sp
			_:
				var bx := BoxMesh.new()
				bx.size = Vector3.ONE
				mm.mesh = bx
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i])
			mm.set_instance_color(i, _col[kind][i])
			mm.set_instance_custom_data(i, _custom[kind][i])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Base_" + kind
		mmi.multimesh = mm
		mmi.material_override = spec[1]
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON \
			if bool(spec[3]) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if float(spec[2]) > 0.0:
			mmi.visibility_range_end = float(spec[2])
			mmi.visibility_range_end_margin = 24.0
		mmi.custom_aabb = AABB(Vector3(-1460.0, -1.0, -95.0),
			Vector3(110.0, 24.0, 155.0))
		root.add_child(mmi)
		draw_calls += 1
		instances += list.size()
		stats[kind] = list.size()
	stats["draw_calls"] = draw_calls
	stats["instances"] = instances
