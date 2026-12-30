extends RefCounted
class_name AtmosphereBuilder

## Atmosphere / ground-wear layer (30 Dec, second prompt), built
## after DistrictDetailBuilder. Environment only: tank, physics
## and zombie AI untouched; GeoJSON coordinates, flat rect, sopki
## belt and existing draw-call budgets untouched (this layer adds
## its own counted MultiMesh draw calls, reported in stats).
##
##   ground    worn-asphalt / trampled-dirt / worn-grass / mud
##             patches from one mipmapped atlas (INSTANCE_CUSTOM
##             cell, feathered alpha), courtyards, road verges,
##             GSK lane, old-town yards; puddles driven by the
##             wetness parameter (WeatherSystem rain feeds it)
##   props     concrete blocks, fence remnants, bus stops, bushes,
##             rocks, tyre stacks - complements DistrictDetail,
##             does not duplicate its benches/urns/containers
##   edge      soft forest edge: sparse birches, shrubs and rocks
##             in the band between districts and the sopki forest,
##             density falling off toward the city, GeoAlign masks
##   light     overcast / dusk presets (readable shadows, aerial
##             fog on the far belt), horizon smoke columns as
##             translucent puffs, no extra OmniLights

static var stats: Dictionary = {}
static var _items: Dictionary = {}
static var _puddle_mat: StandardMaterial3D = null
static var wetness: float = 0.35

const LIGHT_PRESETS := {
	"overcast": {"sun_e": 0.82, "sun": Color(0.90, 0.92, 0.96),
		"amb_e": 0.55, "fog": Color(0.44, 0.48, 0.54),
		"fog_d": 0.0016, "fog_begin": 150.0, "fog_end": 420.0,
		"exposure": 0.94, "shadow_blur": 2.2},
	"dusk": {"sun_e": 0.42, "sun": Color(1.0, 0.72, 0.48),
		"amb_e": 0.30, "fog": Color(0.30, 0.32, 0.42),
		"fog_d": 0.0020, "fog_begin": 120.0, "fog_end": 380.0,
		"exposure": 0.78, "shadow_blur": 1.8},
	"clear": {"sun_e": 1.05, "sun": Color(1.0, 0.94, 0.84),
		"amb_e": 0.62, "fog": Color(0.46, 0.52, 0.58),
		"fog_d": 0.0014, "fog_begin": 170.0, "fog_end": 420.0,
		"exposure": 0.92, "shadow_blur": 1.6},
}

static func apply_light_preset(name: String, env: Environment,
		sun: DirectionalLight3D) -> void:
	# Aerial perspective: fog reaches the far belt/tower without
	# washing the playable streets; shadows stay readable (blur
	# up, energy down) instead of disappearing under overcast.
	var p: Dictionary = LIGHT_PRESETS.get(name, LIGHT_PRESETS["clear"])
	if sun != null:
		sun.light_energy = float(p["sun_e"])
		sun.light_color = p["sun"]
		sun.shadow_blur = float(p["shadow_blur"])
		sun.shadow_enabled = true
	if env != null:
		env.ambient_light_energy = float(p["amb_e"])
		env.fog_enabled = true
		env.fog_light_color = p["fog"]
		env.fog_density = float(p["fog_d"])
		env.fog_depth_begin = float(p["fog_begin"])
		env.fog_depth_end = float(p["fog_end"])
		env.tonemap_exposure = float(p["exposure"])

static func set_wetness(v: float) -> void:
	# Cheap wet look: puddles fade in and sharpen, no reflections
	# pass. WeatherSystem rain drives this to 1, clear back to 0.35.
	wetness = clampf(v, 0.0, 1.0)
	if _puddle_mat != null:
		_puddle_mat.albedo_color.a = 0.25 + wetness * 0.55
		_puddle_mat.roughness = lerpf(0.35, 0.06, wetness)

static func _roll(seed_v: int, a: int, b: int) -> float:
	return fposmod(sin(float(seed_v) * 12.9898 + float(a) * 78.233
		+ float(b) * 37.719) * 43758.5453, 1.0)

static func _put(kind: String, xf: Transform3D,
		col: Color = Color.WHITE, custom: Color = Color(0, 0, 0, 1)) -> void:
	if not _items.has(kind):
		_items[kind] = []
	_items[kind].append([xf, col, custom])
	stats[kind] = int(stats.get(kind, 0)) + 1

static func _xf(pos: Vector3, yaw: float, scl: Vector3) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw).scaled(scl), pos)

static func build(world_root: Node3D) -> Dictionary:
	stats = {"light_presets": LIGHT_PRESETS.keys(), "wetness": wetness}
	_items = {}
	var group := Node3D.new()
	group.name = "Atmosphere"
	world_root.add_child(group)
	_ground_patches()
	_props()
	_forest_edge()
	_horizon_smoke()
	stats["draw_calls"] = _finish(group)
	stats["alignment"] = GeoAlign.audit_alignment()
	group.set_meta("atmosphere_stats", stats)
	return {"group": group, "atmosphere_stats": stats}

# ---------------------------------------------------------------- ground

static func _patch(p: Vector2, y: float, size: Vector2, cell: int,
		seed_v: int) -> void:
	_put("ground_patch", _xf(Vector3(p.x, y, p.y),
		_roll(seed_v, 1, 2) * TAU, Vector3(size.x, 1.0, size.y)),
		Color.WHITE, Color(float(cell), 0, 0, 1))

static func _puddle(p: Vector2, y: float, seed_v: int) -> void:
	var s := 1.6 + _roll(seed_v, 3, 4) * 2.6
	_put("puddle", _xf(Vector3(p.x, y, p.y),
		_roll(seed_v, 5, 6) * TAU, Vector3(s, 1.0, s * 0.62)),
		Color.WHITE)

static func _ground_patches() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261231
	# Courtyards / wasteland between Avtozavod blocks.
	for i in 90:
		var p := Vector2(rng.randf_range(-145.0, 145.0),
			rng.randf_range(-78.0, 78.0))
		if absf(p.y) < 11.0 or GeoAlign.mask_blocked(p, 1.0):
			continue
		_patch(p, 0.045, Vector2(rng.randf_range(6.0, 15.0),
			rng.randf_range(5.0, 11.0)), i % 4, i)
		if i % 3 == 0:
			_puddle(p + Vector2(rng.randf_range(-3, 3),
				rng.randf_range(-3, 3)), 0.07, i)
	# Old-town yards and verges: dirt/mud by the private houses.
	for i in 110:
		var p := Vector2(rng.randf_range(-705.0, -435.0),
			rng.randf_range(14.0, 272.0))
		if GeoAlign.mask_blocked(p, 0.5):
			continue
		_patch(p, 0.075, Vector2(rng.randf_range(5.0, 12.0),
			rng.randf_range(4.0, 9.0)), 1 + i % 3, 1000 + i)
		if i % 4 == 0:
			_puddle(p, 0.10, 1000 + i)
	# East-bank courtyards + GSK lane mud.
	for i in 70:
		var p := Vector2(rng.randf_range(205.0, 430.0),
			rng.randf_range(-260.0, 260.0))
		if GeoAlign.mask_blocked(p, 1.0):
			continue
		_patch(p, 0.06, Vector2(rng.randf_range(6.0, 14.0),
			rng.randf_range(5.0, 10.0)), i % 4, 2000 + i)
		if i % 3 == 0:
			_puddle(p, 0.09, 2000 + i)
	for i in 10:
		_patch(Vector2(214.0 + float(i) * 10.0, 230.5), 0.05,
			Vector2(11.0, 7.5), 3 if i % 2 == 0 else 1, 3000 + i)
		_puddle(Vector2(218.0 + float(i) * 10.0, 230.5), 0.08, 3000 + i)
	# Mashgorodok + highway verges.
	for i in 36:
		var p := Vector2(rng.randf_range(-330.0, -215.0),
			rng.randf_range(-60.0, 45.0))
		if absf(p.y) < 9.0:
			continue
		_patch(p, 0.045, Vector2(rng.randf_range(6.0, 13.0),
			rng.randf_range(5.0, 10.0)), i % 4, 4000 + i)
	for i in 26:
		var p := Vector2(-700.0 + float(i) * 22.0,
			(11.5 if i % 2 == 0 else -11.5))
		_patch(p, 0.04, Vector2(16.0, 5.5), 1 + i % 3, 5000 + i)

# ---------------------------------------------------------------- props

static func _bus_stop(p: Vector2, yaw: float) -> void:
	# Shelter: roof slab, back panel, bench, sign plate. Posts and
	# bench reuse prop kinds so the whole stop is shared batches.
	var dir := Vector2(cos(yaw), -sin(yaw))
	var side := Vector2(-dir.y, dir.x)
	_put("shelter_roof", _xf(Vector3(p.x, 2.55, p.y), yaw,
		Vector3(4.6, 0.14, 1.7)), Color(0.36, 0.42, 0.46))
	var back := p - side * 0.75
	_put("shelter_back", _xf(Vector3(back.x, 1.25, back.y), yaw,
		Vector3.ONE), Color(0.55, 0.62, 0.66, 0.55))
	for s in [-2.0, 2.0]:
		var post: Vector2 = p + dir * s - side * 0.7
		_put("prop_post", _xf(Vector3(post.x, 1.3, post.y), 0.0,
			Vector3.ONE), Color(0.30, 0.31, 0.33))
	_put("shelter_bench", _xf(Vector3(back.x, 0.55, back.y), yaw,
		Vector3.ONE), Color(0.42, 0.31, 0.20))
	var sign_p := p + dir * 2.8
	_put("prop_post", _xf(Vector3(sign_p.x, 1.5, sign_p.y), 0.0,
		Vector3(0.8, 0.6, 0.8)), Color(0.42, 0.43, 0.45))
	_put("stop_sign", _xf(Vector3(sign_p.x, 2.95, sign_p.y), yaw,
		Vector3.ONE), Color.WHITE, Color(0, 0, 0, 1))

static func _props() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	# Concrete blocks and fence remnants in courtyards / wasteland.
	for i in 64:
		var p := Vector2(rng.randf_range(-140.0, 140.0),
			rng.randf_range(-75.0, 75.0))
		if absf(p.y) < 11.0 or GeoAlign.mask_blocked(p, 0.8):
			continue
		_put("concrete_block", _xf(Vector3(p.x, 0.4, p.y),
			rng.randf_range(0.0, TAU), Vector3.ONE),
			Color(0.58, 0.57, 0.54).lerp(Color(0.44, 0.43, 0.40),
				_roll(i, 1, 1)))
	for i in 40:
		var p := Vector2(rng.randf_range(-700.0, -440.0),
			rng.randf_range(16.0, 268.0))
		if GeoAlign.mask_blocked(p, 0.8):
			continue
		_put("concrete_block", _xf(Vector3(p.x, 0.4, p.y),
			rng.randf_range(0.0, TAU), Vector3.ONE),
			Color(0.55, 0.53, 0.49))
		if i % 2 == 0:
			_put("fence_remnant", _xf(Vector3(p.x + 2.2, 0.65, p.y),
				rng.randf_range(0.0, TAU), Vector3.ONE),
				Color(0.40, 0.42, 0.44, 0.8))
	# Tyre stacks by garages and courtyards.
	for i in 26:
		var p := Vector2(212.0 + float(i % 13) * 7.6,
			222.2 if i < 13 else 238.8)
		_put("tyre_stack", _xf(Vector3(p.x, 0.42, p.y), 0.0, Vector3.ONE),
			Color(0.13, 0.13, 0.14))
	for i in 18:
		var p := Vector2(rng.randf_range(-130.0, 130.0),
			(-40.0 if i % 2 == 0 else 40.0) + rng.randf_range(-3, 3))
		if GeoAlign.mask_blocked(p, 0.5):
			continue
		_put("tyre_stack", _xf(Vector3(p.x, 0.42, p.y), 0.0, Vector3.ONE),
			Color(0.15, 0.15, 0.16))
	# Bus stops where DistrictDetail did not already dress the road:
	# old-town main street, east bank, Mashgorodok, prospekt ends.
	_bus_stop(Vector2(-568, 118), PI * 0.5)
	_bus_stop(Vector2(-556, 196), PI * 0.5)
	_bus_stop(Vector2(292, 12), 0.0)
	_bus_stop(Vector2(348, -44), PI * 0.5)
	_bus_stop(Vector2(-238, -13), 0.0)
	_bus_stop(Vector2(-124, -10.4), 0.0)
	_bus_stop(Vector2(118, 10.4), PI)
	# Rare bushes in courtyards (panelki entrances already have some).
	for i in 90:
		var p := Vector2(rng.randf_range(-145.0, 430.0),
			rng.randf_range(-120.0, 120.0))
		if absf(p.y) < 10.0 or GeoAlign.mask_blocked(p, 0.6):
			continue
		var s := rng.randf_range(0.7, 1.5)
		_put("bush", _xf(Vector3(p.x, 0.45 * s, p.y),
			rng.randf_range(0.0, TAU), Vector3(s, s * 0.8, s)),
			Color(0.20, 0.34, 0.17).lerp(Color(0.34, 0.42, 0.20),
				_roll(i, 2, 2)))

# ------------------------------------------------------------- forest edge

static func _forest_edge() -> void:
	# Soft edge between districts and the sopki forest: sparse
	# birches, shrubs and rocks whose density falls off toward the
	# city, so the conifer belt never reads as a sudden wall.
	# Placement by ground height + GeoAlign masks only; the belt
	# geometry and flat rect are not touched.
	var rng := RandomNumberGenerator.new()
	rng.seed = 777001
	var fr := GeoAlign.FLAT_RECT
	var placed := 0
	var tries := 0
	while placed < 340 and tries < 9000:
		tries += 1
		var p := Vector2(
			rng.randf_range(fr.position.x - 130.0,
				fr.position.x + fr.size.x + 130.0),
			rng.randf_range(fr.position.y - 130.0,
				fr.position.y + fr.size.y + 130.0))
		var h := GeoAlign.sample_ground_height(p.x, p.y)
		if h < -0.2 or h > 14.0 or GeoAlign.mask_blocked(p, 3.0):
			continue
		# Density by height: rare at the city edge, thicker upslope.
		if rng.randf() > 0.18 + clampf(h / 14.0, 0.0, 1.0) * 0.82:
			continue
		var s := rng.randf_range(0.75, 1.35)
		var kind_roll := rng.randf()
		if kind_roll < 0.42:
			_put("edge_birch", _xf(Vector3(p.x, h + 4.0 * s, p.y),
				rng.randf_range(0.0, TAU), Vector3(s, s, s)),
				Color(0.40, 0.56, 0.28).lerp(Color(0.52, 0.60, 0.30),
					rng.randf()))
			_put("edge_trunk", _xf(Vector3(p.x, h + 1.6 * s, p.y),
				0.0, Vector3(s, s, s)), Color(0.82, 0.80, 0.76))
		elif kind_roll < 0.78:
			_put("bush", _xf(Vector3(p.x, h + 0.45 * s, p.y),
				rng.randf_range(0.0, TAU), Vector3(s * 1.3, s, s * 1.3)),
				Color(0.18, 0.32, 0.16))
		else:
			_put("rock", _xf(Vector3(p.x, h + 0.35 * s, p.y),
				rng.randf_range(0.0, TAU),
				Vector3(s * rng.randf_range(0.8, 1.8), s * 0.7, s)),
				Color(0.48, 0.47, 0.45).lerp(Color(0.36, 0.35, 0.34),
					rng.randf()))
		placed += 1
	stats["edge_placed"] = placed

static func _horizon_smoke() -> void:
	# Two distant smoke columns (plant east, industrial north):
	# translucent puffs drifting with height, no lights, no
	# particles system. Existing stack smoke stays in EffectsPool.
	for col in [Vector2(430, -210), Vector2(-40, -330)]:
		for i in 9:
			var t := float(i) / 8.0
			var p := Vector3(col.x + t * 26.0, 26.0 + t * 46.0,
				col.y + t * 8.0)
			var s := 5.0 + t * 13.0
			_put("smoke_puff", _xf(p, t * 2.4, Vector3(s, s * 0.62, s)),
				Color(0.62, 0.64, 0.66, lerpf(0.34, 0.10, t)))

# ---------------------------------------------------------------- finish

const GROUND_SHADER := """
shader_type spatial;
render_mode diffuse_lambert, depth_prepass_alpha;
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic;
varying float cell;
void vertex() { cell = INSTANCE_CUSTOM.x; }
void fragment() {
	vec2 cell_uv = (UV + vec2(mod(cell, 2.0), floor(cell / 2.0))) * 0.5;
	vec4 tex = texture(atlas, cell_uv);
	ALBEDO = tex.rgb;
	ALPHA = tex.a;
	ROUGHNESS = 0.96;
}
"""

static func _mat(col: Color, rough: float = 0.92) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.vertex_color_use_as_albedo = true
	if col.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m

static func _finish(group: Node3D) -> int:
	var unit := BoxMesh.new()
	unit.size = Vector3.ONE
	var sign_quad := QuadMesh.new()
	sign_quad.size = Vector2.ONE
	var ground_quad := QuadMesh.new()
	ground_quad.size = Vector2.ONE
	ground_quad.orientation = PlaneMesh.FACE_Y
	var disc := CylinderMesh.new()
	disc.top_radius = 0.5
	disc.bottom_radius = 0.5
	disc.height = 0.03
	disc.radial_segments = 18
	var bush_mesh := SphereMesh.new()
	bush_mesh.radius = 0.65
	bush_mesh.height = 1.1
	bush_mesh.radial_segments = 8
	bush_mesh.rings = 4
	var birch_mesh := SphereMesh.new()
	birch_mesh.radius = 1.9
	birch_mesh.height = 4.4
	birch_mesh.radial_segments = 8
	birch_mesh.rings = 5
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.11
	trunk_mesh.bottom_radius = 0.17
	trunk_mesh.height = 3.4
	trunk_mesh.radial_segments = 6
	var post_mesh := CylinderMesh.new()
	post_mesh.top_radius = 0.07
	post_mesh.bottom_radius = 0.07
	post_mesh.height = 2.6
	post_mesh.radial_segments = 6
	var tyre_mesh := CylinderMesh.new()
	tyre_mesh.top_radius = 0.42
	tyre_mesh.bottom_radius = 0.42
	tyre_mesh.height = 0.84
	tyre_mesh.radial_segments = 12
	var puff_mesh := SphereMesh.new()
	puff_mesh.radius = 0.5
	puff_mesh.height = 1.0
	puff_mesh.radial_segments = 10
	puff_mesh.rings = 6
	var rock_mesh := SphereMesh.new()
	rock_mesh.radius = 0.8
	rock_mesh.height = 1.2
	rock_mesh.radial_segments = 7
	rock_mesh.rings = 4
	var ground_mat := ShaderMaterial.new()
	var gsh := Shader.new()
	gsh.code = GROUND_SHADER
	ground_mat.shader = gsh
	ground_mat.set_shader_parameter("atlas",
		ProceduralTextures.get_texture("ground_atlas"))
	_puddle_mat = StandardMaterial3D.new()
	_puddle_mat.albedo_color = Color(0.16, 0.20, 0.26, 0.44)
	_puddle_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_puddle_mat.metallic = 0.25
	_puddle_mat.metallic_specular = 0.9
	set_wetness(wetness)
	var smoke_mat := _mat(Color(1, 1, 1, 0.3), 1.0)
	smoke_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var defs := {
		"ground_patch": [ground_quad, ground_mat, 0.0],
		"puddle": [disc, _puddle_mat, 0.0],
		"concrete_block": [unit, _mat(Color.WHITE, 0.95), 240.0],
		"fence_remnant": [unit, _mat(Color(1, 1, 1, 0.8), 0.8), 200.0],
		"shelter_roof": [unit, _mat(Color.WHITE, 0.7), 300.0],
		"shelter_back": [unit, _mat(Color(1, 1, 1, 0.55), 0.35), 260.0],
		"shelter_bench": [unit, _mat(Color.WHITE, 0.9), 240.0],
		"prop_post": [post_mesh, _mat(Color.WHITE, 0.7), 260.0],
		"stop_sign": [sign_quad, DistrictDetailBuilder._shader_mat(
			DistrictDetailBuilder.SIGN_SHADER, "road_sign_atlas"), 240.0],
		"tyre_stack": [tyre_mesh, _mat(Color.WHITE, 0.95), 220.0],
		"bush": [bush_mesh, _mat(Color.WHITE, 0.95), 240.0],
		"edge_birch": [birch_mesh, _mat(Color.WHITE, 0.95), 0.0],
		"edge_trunk": [trunk_mesh, _mat(Color.WHITE, 0.9), 0.0],
		"rock": [rock_mesh, _mat(Color.WHITE, 0.97), 0.0],
		"smoke_puff": [puff_mesh, smoke_mat, 0.0],
	}
	var fixed := {"concrete_block": Vector3(2.4, 0.8, 0.7),
		"fence_remnant": Vector3(3.2, 1.3, 0.08),
		"shelter_back": Vector3(4.4, 2.1, 0.08),
		"shelter_bench": Vector3(3.6, 0.14, 0.5)}
	var dc := 0
	var instances := 0
	for kind in _items:
		var list: Array = _items[kind]
		if list.is_empty() or not defs.has(kind):
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = defs[kind][0]
		mm.instance_count = list.size()
		for i in list.size():
			var xf: Transform3D = list[i][0]
			if fixed.has(kind):
				xf.basis = xf.basis.scaled(fixed[kind])
			if kind == "stop_sign":
				xf.basis = xf.basis.scaled(Vector3(0.95, 0.95, 1.0))
			mm.set_instance_transform(i, xf)
			mm.set_instance_color(i, list[i][1])
			mm.set_instance_custom_data(i, list[i][2])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Atmo_" + kind
		mmi.multimesh = mm
		mmi.material_override = defs[kind][1]
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Node at origin with map-wide instances: visibility_range
		# would cull whole layers (the garage lesson), so only the
		# kinds above carry a range for when they are split later;
		# one draw call per kind is the budget here.
		mmi.visibility_range_end = 0.0
		mmi.custom_aabb = AABB(Vector3(-1900, -2, -900),
			Vector3(2800, 160, 1800))
		group.add_child(mmi)
		dc += 1
		instances += list.size()
	stats["instances"] = instances
	return dc
