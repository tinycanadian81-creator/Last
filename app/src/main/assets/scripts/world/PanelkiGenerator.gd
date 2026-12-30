extends RefCounted
class_name PanelkiGenerator
# Procedural Soviet panel-block dressing (own work, no external assets):
# seed-varied archetypes (khrushchevka / brezhnevka / panel series),
# facade finishes, glazed/open balconies in disarray, AC, dishes,
# full entrances (canopy, intercom, number, ramp, bench, urn, bushes),
# ground-floor retail on ~1/3 of street blocks (invented sign atlas,
# no real brand logos), parallax windows, parapets/roof modules,
# end walls, plinth/apron/sidewalk so blocks sit on the ground.
# Everything batches into a handful of MultiMesh draw calls; building
# bodies, footprints, collisions and voxel destruction stay with the
# district builders, so existing heights/layout are never rescaled.

static var stats: Dictionary = {}
static var _xf: Dictionary = {}
static var _custom: Dictionary = {} # kind -> Array[Color] INSTANCE_CUSTOM
static var _signs: Array = [] # [Transform3D, size Vector3, category int]

# ONE facade grid for everything: texture panels, overlay windows,
# balconies, AC, entrances and shops all snap to these bays/floors.
# Facade textures carry NO baked windows (plain panel), so the overlay
# window in each bay is the only window and nothing can drift off-grid.
const FLOOR_H := 2.7
const BAY_W := 3.4
const WIN_Y0 := 1.55

# Retail categories = cells of ProceduralTextures sign atlas.
const SHOP_CATEGORIES := ["produkty", "apteka", "pvz", "pekarnya",
	"hoztovary", "optika", "svyaz", "cvety"]
const FACADE_VARIANTS := ["panel_facade", "panel_facade_beige",
	"panel_facade_grey", "panel_facade_green", "panel_facade_rose"]

static func grid_cols(bw: float) -> int:
	return maxi(2, int(round(bw / BAY_W)))

static func bay_x(bw: float, ci: int) -> float:
	var cols := grid_cols(bw)
	return -bw * 0.5 + bw * (float(ci) + 0.5) / float(cols)

static func window_y(fl: int) -> float:
	return WIN_Y0 + float(fl) * FLOOR_H

static func is_abandoned(seed_v: int) -> bool:
	return _roll(seed_v, 3, 5, 7) < 18

static func sections_for(bw: float) -> int:
	return clampi(int(bw / 12.0), 1, 4)

static func entrance_cols(bw: float) -> Array:
	var cols := grid_cols(bw)
	var out := []
	for si in sections_for(bw):
		var target := -bw * 0.5 + bw * (float(si) + 0.5) / float(sections_for(bw))
		var best := 0
		for ci in cols:
			if absf(bay_x(bw, ci) - target) < absf(bay_x(bw, best) - target):
				best = ci
		if not out.has(best):
			out.append(best)
	return out

# Commerce only on eligible street blocks (red lines / corners in
# spirit): ~55% of those, which lands near 20% of all dressed blocks,
# never everywhere; the rest get plain entrances on both sides.
static func has_shop(bw: float, floors: int, seed_v: int) -> bool:
	return floors >= 4 and bw >= 14.0 and _roll(seed_v, 11, 4, 2) < 55 and not is_abandoned(seed_v)

static func shop_cols(bw: float) -> Array:
	var cols := grid_cols(bw)
	var mid := cols / 2
	return [mid - 1, mid, mid + 1] if cols >= 5 else [mid]

static func shop_category(seed_v: int) -> int:
	return absi(seed_v * 7 + 3) % SHOP_CATEGORIES.size()

# Archetype from real height (existing bodies keep their floors):
# 0 khrushchevka (<=5), 1 brezhnevka (6-9), 2 panel series (10+).
static func archetype(floors: int) -> int:
	return 0 if floors <= 5 else (1 if floors <= 9 else 2)

static func facade_variant(seed_v: int) -> String:
	return FACADE_VARIANTS[absi(seed_v * 13 + 1) % FACADE_VARIANTS.size()]

# Suggested heights for NEW blocks / test quarter by seed; existing
# district bodies are not rescaled (collisions/destruction own them).
static func suggested_floors(seed_v: int) -> int:
	return [5, 5, 9, 9, 12, 14, 16, 17][absi(seed_v) % 8]

const KINDS := ["glaze", "rail", "ac", "antenna", "mast", "door",
	"canopy", "bench", "plate", "vitrine", "seam", "stain", "window",
	"sill", "balcony_slab", "balcony_side", "laundry", "plinth",
	"cornice", "pipe", "step", "lamp", "notice", "awning", "poster",
	"vent", "ac_front", "dish", "intercom", "ent_plate", "ramp", "urn",
	"bush", "fence", "parapet", "roof_hut", "end_box", "apron",
	"sidewalk", "curb"]

static func reset() -> void:
	_xf = {}
	_custom = {}
	for k in KINDS:
		_xf[k] = []
	_signs = []
	stats = {"buildings": 0, "shops": 0, "entrances": 0, "glazed": 0,
		"lit_windows": 0, "abandoned": 0, "detail_instances": 0,
		"archetypes": {}, "facades": {}, "shop_categories": {}}

static func _local(centre: Vector2, yaw: float, lx: float, lz: float) -> Vector2:
	return Vector2(centre.x + cos(yaw) * lx + sin(yaw) * lz,
		centre.y - sin(yaw) * lx + cos(yaw) * lz)

static func _put(kind: String, centre: Vector2, yaw: float, lx: float, y: float, lz: float, scl: Vector3 = Vector3.ONE) -> void:
	var p := _local(centre, yaw, lx, lz)
	(_xf[kind] as Array).append(Transform3D(Basis(Vector3.UP, yaw).scaled(scl), Vector3(p.x, y, p.y)))

static func _put_tilt(kind: String, centre: Vector2, yaw: float, lx: float, y: float, lz: float, tilt: float) -> void:
	var p := _local(centre, yaw, lx, lz)
	var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, tilt)
	(_xf[kind] as Array).append(Transform3D(b, Vector3(p.x, y, p.y)))

# Textured quads face +Z locally; flip on the far facade.
static func _put_face(kind: String, centre: Vector2, yaw: float, lx: float, y: float, lz: float, side: float) -> void:
	var p := _local(centre, yaw, lx, lz)
	var fyaw := yaw if side > 0.0 else yaw + PI
	(_xf[kind] as Array).append(Transform3D(Basis(Vector3.UP, fyaw), Vector3(p.x, y, p.y)))

static func _put_window(centre: Vector2, yaw: float, lx: float, y: float, lz: float, side: float, variant: int) -> void:
	_put_face("window", centre, yaw, lx, y, lz, side)
	if not _custom.has("window"):
		_custom["window"] = []
	# INSTANCE_CUSTOM: x = atlas cell, y = evening emission strength.
	var emit := 0.55 if variant == 1 else (0.5 if variant == 3 else 0.0)
	(_custom["window"] as Array).append(Color(float(variant), emit, 0.0, 1.0))

static func _roll(seed_v: int, a: int, b: int, c: int) -> int:
	return absi(seed_v * 31 + a * 17 + b * 7 + c * 13) % 100

static func _bump(dict_key: String, sub: String) -> void:
	var d: Dictionary = stats[dict_key]
	d[sub] = int(d.get(sub, 0)) + 1
	stats[dict_key] = d

# Dress one panel/khrushchevka block. street_side = +1/-1 local z side
# that faces the street (shops + numbers go there), 0 = both plain.
# with_windows: add window overlays (east GIS blocks); Avtozavod blocks
# already get windows/balconies from MiassCityBuilder, so only dressing.
static func decorate(centre: Vector2, bw: float, bd: float, floors: int,
		yaw: float, seed_v: int, street_side: float, with_windows: bool) -> void:
	if _xf.is_empty():
		reset()
	stats["buildings"] = int(stats["buildings"]) + 1
	var bh := float(floors) * FLOOR_H
	var abandoned := is_abandoned(seed_v)
	if abandoned:
		stats["abandoned"] = int(stats["abandoned"]) + 1
	var arch := archetype(floors)
	_bump("archetypes", str(arch))
	_bump("facades", facade_variant(seed_v))
	var cols := grid_cols(bw)
	var sections := sections_for(bw)
	var ent_cols := entrance_cols(bw)
	var shp_cols := shop_cols(bw)
	var shop := street_side != 0.0 and has_shop(bw, floors, seed_v)
	var door_side0 := -street_side if street_side != 0.0 else 1.0
	# Ground line: apron slab, street sidewalk + curb, plinth, cornice,
	# corner drainpipes. Blocks must not float over the backdrop.
	_put("apron", centre, yaw, 0.0, 0.06, 0.0, Vector3(bw + 1.8, 1.0, bd + 1.8))
	if street_side != 0.0:
		_put("sidewalk", centre, yaw, 0.0, 0.10,
			(bd * 0.5 + 2.2) * street_side, Vector3(bw + 2.0, 1.0, 2.6))
		_put("curb", centre, yaw, 0.0, 0.13,
			(bd * 0.5 + 3.6) * street_side, Vector3(bw + 2.0, 1.0, 1.0))
	for side_v2 in [-1.0, 1.0]:
		var sd: float = side_v2
		_put("plinth", centre, yaw, 0.0, 0.42, bd * 0.5 * sd + 0.07 * sd, Vector3(bw, 1.0, 1.0))
		# Plinth cap ledge (отлив): light line where цоколь meets wall.
		_put("cornice", centre, yaw, 0.0, 0.90, bd * 0.5 * sd + 0.10 * sd, Vector3(bw, 0.35, 1.0))
		_put("cornice", centre, yaw, 0.0, bh - 0.22, bd * 0.5 * sd + 0.10 * sd, Vector3(bw, 1.0, 1.0))
		_put("pipe", centre, yaw, bw * 0.5 - 0.35, bh * 0.5, bd * 0.5 * sd + 0.18 * sd, Vector3(1.0, bh, 1.0))
		_put("pipe", centre, yaw, -bw * 0.5 + 0.35, bh * 0.5, bd * 0.5 * sd + 0.18 * sd, Vector3(1.0, bh, 1.0))
	# Plinth wraps the end walls too (was facade-only, ends floated).
	for end_v2 in [-1.0, 1.0]:
		var ed: float = end_v2
		_put("plinth", centre, yaw, bw * 0.5 * ed + 0.07 * ed, 0.42, 0.0, Vector3(0.14, 1.0, bd / 0.14))
	# End walls: panel seams, tone band, rare utility boxes/pipes.
	for end_v in [-1.0, 1.0]:
		var ex: float = end_v
		for fl in range(1, floors):
			_put("seam", centre, yaw, bw * 0.5 * ex + 0.04 * ex, float(fl) * FLOOR_H, 0.0,
				Vector3(0.06, 1.0, bd))
		if _roll(seed_v, 21, int(ex + 2), 4) < 55:
			_put("end_box", centre, yaw, bw * 0.5 * ex + 0.22 * ex, 1.6, bd * 0.22)
		if _roll(seed_v, 22, int(ex + 2), 4) < 40:
			_put("pipe", centre, yaw, bw * 0.5 * ex + 0.18 * ex, bh * 0.5, -bd * 0.3,
				Vector3(1.0, bh, 1.0))
	# Roof: parapet ring, vents, exit hut, antennas/mast by budget.
	_put("parapet", centre, yaw, 0.0, bh + 0.28, bd * 0.5 - 0.12, Vector3(bw, 1.0, 1.0))
	_put("parapet", centre, yaw, 0.0, bh + 0.28, -bd * 0.5 + 0.12, Vector3(bw, 1.0, 1.0))
	_put("parapet", centre, yaw, bw * 0.5 - 0.12, bh + 0.28, 0.0, Vector3(0.24, 1.0, bd))
	_put("parapet", centre, yaw, -bw * 0.5 + 0.12, bh + 0.28, 0.0, Vector3(0.24, 1.0, bd))
	_put("vent", centre, yaw, -bw * 0.22, bh + 0.55, bd * 0.18)
	_put("vent", centre, yaw, bw * 0.26, bh + 0.55, -bd * 0.16)
	if floors >= 5:
		_put("roof_hut", centre, yaw, bw * 0.12, bh + 0.75, -bd * 0.12)
	for ai in 2:
		_put("antenna", centre, yaw, -bw * 0.3 + float(ai) * bw * 0.55, bh + 1.6, 0.0)
	if arch == 2 or _roll(seed_v, 31, 2, 9) < 25:
		_put("mast", centre, yaw, bw * 0.38, bh + 2.6, bd * 0.28)
	# Balcony rhythm by archetype: khrushchevka sparse, brezhnevka
	# every other bay, panel series paired columns.
	var bal_step := 3 if arch == 0 else 2
	var glaze_pct := 38 if arch == 0 else (52 if arch == 1 else 62)
	for side_v in [-1.0, 1.0]:
		var side: float = side_v
		var face := bd * 0.5 * side
		for fl in range(1, floors):
			_put("seam", centre, yaw, 0.0, float(fl) * FLOOR_H, face + 0.04 * side, Vector3(bw, 1.0, 1.0))
		for fl in floors:
			var wy := window_y(fl)
			for ci in cols:
				var lx := bay_x(bw, ci)
				var r := _roll(seed_v, fl, ci, int(side + 2))
				var ground_blocked := fl == 0 and ((side == door_side0 and ent_cols.has(ci)) or (shop and side == street_side and shp_cols.has(ci)))
				if with_windows and not ground_blocked:
					var variant := 0
					if not abandoned and r < 18:
						variant = 1
						stats["lit_windows"] = int(stats["lit_windows"]) + 1
					elif not abandoned and r < 26:
						variant = 3
						stats["lit_windows"] = int(stats["lit_windows"]) + 1
					elif r < 46:
						variant = 2
					# Dark reveal behind the glass: window reads recessed
					# into the panel instead of pasted on it.
					_put("seam", centre, yaw, lx, wy, face + 0.045 * side, Vector3(1.52, 24.0, 1.0))
					_put_window(centre, yaw, lx, wy, face + 0.10 * side, side, variant)
					_put("sill", centre, yaw, lx, wy - 0.78, face + 0.16 * side)
				# No balconies over the shop sign (they hid the lettering).
				if fl > 0 and (ci + seed_v) % bal_step == 0 \
						and not (fl == 1 and shop and side == street_side and shp_cols.has(ci)):
					var bz := face + 0.52 * side
					_put("balcony_slab", centre, yaw, lx, wy - 0.92, bz)
					_put("balcony_side", centre, yaw, lx - 1.02, wy - 0.42, bz)
					_put("balcony_side", centre, yaw, lx + 1.02, wy - 0.42, bz)
					if r < glaze_pct and not abandoned:
						_put_face("glaze", centre, yaw, lx, wy - 0.12, bz + 0.44 * side, side)
						stats["glazed"] = int(stats["glazed"]) + 1
					else:
						_put_face("rail", centre, yaw, lx, wy - 0.48, bz + 0.44 * side, side)
						if not abandoned and r >= 82:
							_put_face("laundry", centre, yaw, lx, wy - 0.30, bz + 0.50 * side, side)
					# Rare satellite dish on the balcony rail.
					if not abandoned and _roll(seed_v, fl, ci, 41) >= 92:
						_put("dish", centre, yaw, lx + 0.85, wy - 0.05, bz + 0.48 * side)
				if fl > 0 and r >= 70 and r < 84 and not abandoned:
					_put("ac", centre, yaw, lx + 0.75, wy - 0.95, face + 0.24 * side)
					_put_face("ac_front", centre, yaw, lx + 0.75, wy - 0.95, face + 0.43 * side, side)
		for si in 3:
			if _roll(seed_v, si, 9, int(side + 2)) < 60:
				var sx := bay_x(bw, si * maxi(1, cols / 3)) + bw / float(cols) * 0.5
				_put("stain", centre, yaw, sx, bh * 0.62, face + 0.05 * side, Vector3(0.55, bh * 0.55, 1.0))
	# Full entrances per section on the courtyard side.
	var door_side := door_side0
	for s in sections:
		var lx := bay_x(bw, ent_cols[s])
		var fz := bd * 0.5 * door_side
		_put_face("door", centre, yaw, lx, 1.15, fz + 0.10 * door_side, door_side)
		_put("canopy", centre, yaw, lx, 2.45, fz + 0.65 * door_side)
		_put("step", centre, yaw, lx, 0.14, fz + 0.55 * door_side)
		_put_tilt("ramp", centre, yaw, lx - 1.55, 0.16, fz + 0.85 * door_side, -0.16 * door_side)
		_put("intercom", centre, yaw, lx + 0.82, 1.45, fz + 0.16 * door_side)
		_put("ent_plate", centre, yaw, lx - 0.82, 2.05, fz + 0.12 * door_side)
		_put("lamp", centre, yaw, lx + 0.95, 2.62, fz + 0.22 * door_side)
		_put_face("notice", centre, yaw, lx - 1.35, 1.55, fz + 0.10 * door_side, door_side)
		_put("bench", centre, yaw, lx + 1.9, 0.45, fz + 1.15 * door_side)
		_put("urn", centre, yaw, lx + 1.15, 0.32, fz + 1.05 * door_side)
		# Palisadnik: low fence + bushes flanking the entrance path.
		for bx in [-2.4, 2.6]:
			_put("fence", centre, yaw, lx + bx, 0.28, fz + 1.7 * door_side)
			_put("bush", centre, yaw, lx + bx, 0.42, fz + 1.25 * door_side)
		stats["entrances"] = int(stats["entrances"]) + 1
	# House-number plate + ground-floor retail slot on the street side.
	if street_side != 0.0:
		_put("plate", centre, yaw, bay_x(bw, 0), window_y(1) + 0.95, bd * 0.5 * street_side + 0.10 * street_side)
		if shop:
			var bay_w: float = bw / float(cols)
			var sign_w := bay_w * float(shp_cols.size())
			var shop_cx := bay_x(bw, shp_cols[shp_cols.size() / 2])
			var sp := _local(centre, yaw, shop_cx, bd * 0.5 * street_side + 0.16 * street_side)
			var sign_yaw := yaw if street_side > 0.0 else yaw + PI
			var cat := shop_category(seed_v)
			_signs.append([Transform3D(Basis(Vector3.UP, sign_yaw), Vector3(sp.x, 3.05, sp.y)),
				Vector3(sign_w, 0.95, 0.14), cat])
			_bump("shop_categories", SHOP_CATEGORIES[cat])
			for vi in shp_cols:
				_put_face("vitrine", centre, yaw, bay_x(bw, vi),
					1.25, bd * 0.5 * street_side + 0.12 * street_side, street_side)
			_put("awning", centre, yaw, shop_cx, 2.42, bd * 0.5 * street_side + 0.55 * street_side, Vector3(sign_w, 1.0, 1.0))
			_put_face("poster", centre, yaw, bay_x(bw, shp_cols[0]) - bay_w * 0.5, 1.35, bd * 0.5 * street_side + 0.12 * street_side, street_side)
			stats["shops"] = int(stats["shops"]) + 1

static func _mat(col: Color, rough: float = 0.85, emission: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	if col.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = emission
	return m

static func _tex_mat_emissive(tex_key: String, energy: float) -> StandardMaterial3D:
	var m := ProceduralTextures.make_material(tex_key, Color(0.72, 0.68, 0.62), 0.45)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.82, 0.50)
	m.emission_texture = ProceduralTextures.get_texture(tex_key)
	m.emission_energy_multiplier = energy
	return m

# Window shader: atlas cell + emission from INSTANCE_CUSTOM, one-layer
# pseudo-parallax of the room texture (depth clamped so steep isometric
# angles cannot invert it), frame stays put, soft glass glint.
# Plain spatial shader: identical in GL Compatibility and Mobile.
const WINDOW_SHADER := """
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic;
uniform float parallax_depth : hint_range(0.0, 0.08) = 0.045;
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
	shift = clamp(shift * parallax_depth / facing, vec2(-0.05), vec2(0.05));
	// Parallax only inside the glass inset; frame/mullions stay fixed.
	vec2 inset = smoothstep(vec2(0.06), vec2(0.16), UV)
		* smoothstep(vec2(0.94), vec2(0.84), UV);
	vec2 uv = UV - shift * inset.x * inset.y;
	vec2 cell_uv = (uv + vec2(mod(cell, 2.0), floor(cell / 2.0))) * 0.5;
	vec4 tex = texture(atlas, cell_uv);
	// Contrast + reveal AO: glass darkens toward the frame edges so
	// the window sits in a socket, not on the facade surface.
	vec3 col = pow(tex.rgb, vec3(1.18)) * 1.06;
	float ao = 0.55 + 0.45 * inset.x * inset.y;
	ALBEDO = col * ao;
	ROUGHNESS = 0.35;
	SPECULAR = 0.65;
	EMISSION = tex.rgb * emit;
}
"""

# Sign shader: atlas cell from INSTANCE_CUSTOM, lightbox emission so
# signs read at night without extra lights; slot faces wall normal.
const SIGN_SHADER := """
shader_type spatial;
render_mode diffuse_lambert;
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic;
uniform float lightbox : hint_range(0.0, 1.5) = 0.45;
varying float cell;
void vertex() { cell = INSTANCE_CUSTOM.x; }
void fragment() {
	vec2 cell_uv = vec2((UV.x + mod(cell, 2.0)) * 0.5,
		(UV.y + floor(cell / 2.0)) * 0.25);
	vec4 tex = texture(atlas, cell_uv);
	ALBEDO = tex.rgb;
	ROUGHNESS = 0.5;
	EMISSION = tex.rgb * lightbox;
}
"""

static func _shader_mat(code: String, tex_key: String) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = code
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("atlas", ProceduralTextures.get_texture(tex_key))
	return m

static func finish(parent: Node3D) -> int:
	var defs := {
		"glaze": [Vector3(2.05, 1.55, 0.05), ProceduralTextures.make_material("balcony_glaze", Color.WHITE, 0.35)],
		"rail": [Vector3(2.05, 0.85, 0.05), ProceduralTextures.make_material("balcony_rail", Color.WHITE, 0.7)],
		"balcony_slab": [Vector3(2.15, 0.16, 0.95), _mat(Color(0.55, 0.53, 0.48), 0.9)],
		"balcony_side": [Vector3(0.10, 0.95, 0.90), _mat(Color(0.60, 0.57, 0.50), 0.9)],
		"laundry": [Vector3(1.5, 0.75, 0.04), ProceduralTextures.make_material("laundry_tex", Color.WHITE, 0.9)],
		"sill": [Vector3(1.45, 0.10, 0.28), _mat(Color(0.72, 0.70, 0.64), 0.85)],
		"plinth": [Vector3(1.0, 0.85, 0.14), _mat(Color(0.38, 0.36, 0.33), 0.95)],
		"cornice": [Vector3(1.0, 0.34, 0.20), _mat(Color(0.78, 0.74, 0.66), 0.88)],
		"pipe": [Vector3(0.16, 1.0, 0.16), _mat(Color(0.42, 0.38, 0.34), 0.8)],
		"step": [Vector3(2.0, 0.28, 1.1), _mat(Color(0.52, 0.50, 0.46), 0.95)],
		"lamp": [Vector3(0.28, 0.20, 0.28), _mat(Color(1.0, 0.82, 0.45), 0.4, 1.4)],
		"notice": [Vector3(0.75, 0.95, 0.04), ProceduralTextures.make_material("notice_tex", Color.WHITE, 0.85)],
		"awning": [Vector3(1.0, 0.10, 1.15), _mat(Color(0.55, 0.24, 0.20), 0.85)],
		"poster": [Vector3(0.85, 1.25, 0.04), ProceduralTextures.make_material("poster_tex", Color.WHITE, 0.85)],
		"vent": [Vector3(0.65, 1.1, 0.65), _mat(Color(0.55, 0.56, 0.57), 0.8)],
		"ac_front": [Vector3(0.85, 0.6, 0.04), ProceduralTextures.make_material("ac_tex", Color.WHITE, 0.7)],
		"ac": [Vector3(0.85, 0.6, 0.35), _mat(Color(0.82, 0.84, 0.85), 0.7)],
		"antenna": [Vector3(0.07, 2.6, 0.07), _mat(Color(0.25, 0.26, 0.28), 0.6)],
		"mast": [Vector3(0.12, 5.2, 0.12), _mat(Color(0.30, 0.31, 0.33), 0.6)],
		"door": [Vector3(1.3, 2.3, 0.05), ProceduralTextures.make_material("door_tex", Color.WHITE, 0.8)],
		"canopy": [Vector3(2.4, 0.14, 1.4), _mat(Color(0.42, 0.44, 0.46), 0.8)],
		"bench": [Vector3(1.9, 0.12, 0.55), _mat(Color(0.38, 0.27, 0.17), 0.9)],
		"plate": [Vector3(0.85, 0.6, 0.1), _mat(Color(0.10, 0.22, 0.48), 0.55, 0.25)],
		"vitrine": [Vector3(2.6, 1.9, 0.05), _tex_mat_emissive("vitrine_tex", 0.35)],
		"seam": [Vector3(1.0, 0.07, 0.05), _mat(Color(0.32, 0.31, 0.29), 0.95)],
		"stain": [Vector3(0.7, 1.0, 0.04), _mat(Color(0.30, 0.29, 0.26, 0.28), 0.95)],
		"window": [Vector3(1.3, 1.5, 0.05), _shader_mat(WINDOW_SHADER, "window_atlas")],
		"dish": [Vector3(0.62, 0.62, 0.10), _mat(Color(0.80, 0.82, 0.84), 0.55)],
		"intercom": [Vector3(0.22, 0.34, 0.08), _mat(Color(0.22, 0.24, 0.26), 0.6)],
		"ent_plate": [Vector3(0.42, 0.42, 0.06), _mat(Color(0.12, 0.30, 0.55), 0.55, 0.3)],
		"ramp": [Vector3(0.95, 0.10, 1.9), _mat(Color(0.50, 0.48, 0.44), 0.95)],
		"urn": [Vector3(0.42, 0.64, 0.42), _mat(Color(0.28, 0.36, 0.30), 0.8)],
		"bush": [Vector3(1.15, 0.85, 1.15), _mat(Color(0.20, 0.36, 0.18), 0.95)],
		"fence": [Vector3(1.7, 0.55, 0.06), _mat(Color(0.30, 0.42, 0.32), 0.85)],
		"parapet": [Vector3(1.0, 0.55, 0.24), _mat(Color(0.62, 0.59, 0.52), 0.9)],
		"roof_hut": [Vector3(2.4, 1.5, 2.0), _mat(Color(0.58, 0.55, 0.49), 0.9)],
		"end_box": [Vector3(0.35, 1.5, 1.1), _mat(Color(0.48, 0.50, 0.52), 0.8)],
		"apron": [Vector3(1.0, 0.12, 1.0), _mat(Color(0.46, 0.45, 0.42), 0.97)],
		"sidewalk": [Vector3(1.0, 0.14, 1.0), _mat(Color(0.58, 0.57, 0.54), 0.95)],
		"curb": [Vector3(1.0, 0.20, 0.28), _mat(Color(0.68, 0.67, 0.63), 0.92)],
	}
	var quad_kinds := {"glaze": 1, "rail": 1, "laundry": 1, "notice": 1,
		"poster": 1, "ac_front": 1, "door": 1, "vitrine": 1, "window": 1}
	# Small dressing fades first; windows/signs carry the night look.
	var vis := {"laundry": 150.0, "notice": 150.0, "poster": 170.0,
		"intercom": 120.0, "ent_plate": 150.0, "urn": 150.0,
		"fence": 170.0, "bush": 190.0, "dish": 200.0, "ac_front": 220.0,
		"ac": 220.0, "lamp": 220.0, "bench": 200.0}
	var draw_calls := 0
	var detail_instances := 0
	for kind in defs:
		var list: Array = _xf.get(kind, [])
		if list.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		if _custom.has(kind):
			mm.use_custom_data = true
		if quad_kinds.has(kind):
			var quad := QuadMesh.new()
			quad.size = Vector2(defs[kind][0].x, defs[kind][0].y)
			mm.mesh = quad
		elif kind == "bush":
			var sph := SphereMesh.new()
			sph.radius = 0.58
			sph.height = 0.9
			sph.radial_segments = 8
			sph.rings = 4
			mm.mesh = sph
		else:
			var unit := BoxMesh.new()
			unit.size = defs[kind][0]
			mm.mesh = unit
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i])
			if _custom.has(kind):
				mm.set_instance_custom_data(i, _custom[kind][i])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Panelki_" + kind
		mmi.multimesh = mm
		mmi.material_override = defs[kind][1]
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = float(vis.get(kind, 300.0))
		parent.add_child(mmi)
		draw_calls += 1
		stats[kind] = list.size()
		detail_instances += list.size()
	# All retail signs: one atlas, one draw call, category in custom data.
	if not _signs.is_empty():
		var mm2 := MultiMesh.new()
		mm2.transform_format = MultiMesh.TRANSFORM_3D
		mm2.use_custom_data = true
		var unit2 := QuadMesh.new()
		unit2.size = Vector2.ONE
		mm2.mesh = unit2
		mm2.instance_count = _signs.size()
		for i in _signs.size():
			var xf: Transform3D = _signs[i][0]
			xf.basis = xf.basis.scaled(_signs[i][1])
			mm2.set_instance_transform(i, xf)
			mm2.set_instance_custom_data(i, Color(float(_signs[i][2]), 0, 0, 1))
		var mmi2 := MultiMeshInstance3D.new()
		mmi2.name = "Panelki_sign_atlas"
		mmi2.multimesh = mm2
		mmi2.material_override = _shader_mat(SIGN_SHADER, "sign_atlas")
		mmi2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi2.visibility_range_end = 240.0
		parent.add_child(mmi2)
		draw_calls += 1
		detail_instances += _signs.size()
	stats["draw_calls"] = draw_calls
	stats["detail_instances"] = detail_instances
	return draw_calls
