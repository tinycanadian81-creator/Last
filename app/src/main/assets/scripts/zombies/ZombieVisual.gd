extends Node3D
class_name ZombieVisual

# Hand-drawn procedural zombie: articulated torso/head/arms/legs in bloody
# everyday clothes. Seven appearances (worker, medic, schoolkid, pensioner,
# courier, office, tracksuit). Walk = shambling swing with arms reaching
# forward; attack = both arms chop down at the victim, alternating.
# Parts share cached meshes/materials; ~9 draw calls per zombie.

const APPEARANCES := [
	{"name": "worker", "skin": Color(0.62, 0.58, 0.44), "shirt": Color(0.85, 0.45, 0.10), "pants": Color(0.20, 0.22, 0.30), "hair": Color(0.16, 0.12, 0.08), "hat": 1, "build": 1.05},
	{"name": "medic", "skin": Color(0.70, 0.64, 0.52), "shirt": Color(0.88, 0.90, 0.90), "pants": Color(0.35, 0.55, 0.60), "hair": Color(0.35, 0.22, 0.12), "hat": 2, "build": 0.92},
	{"name": "schoolkid", "skin": Color(0.68, 0.62, 0.48), "shirt": Color(0.20, 0.45, 0.85), "pants": Color(0.16, 0.18, 0.26), "hair": Color(0.10, 0.08, 0.06), "hat": 0, "build": 0.78},
	{"name": "pensioner", "skin": Color(0.66, 0.60, 0.48), "shirt": Color(0.45, 0.36, 0.30), "pants": Color(0.30, 0.28, 0.26), "hair": Color(0.75, 0.75, 0.78), "hat": 3, "build": 0.95},
	{"name": "courier", "skin": Color(0.60, 0.56, 0.42), "shirt": Color(0.15, 0.65, 0.30), "pants": Color(0.12, 0.12, 0.14), "hair": Color(0.08, 0.08, 0.08), "hat": 1, "build": 0.98},
	{"name": "office", "skin": Color(0.72, 0.66, 0.54), "shirt": Color(0.80, 0.82, 0.88), "pants": Color(0.14, 0.15, 0.20), "hair": Color(0.25, 0.16, 0.10), "hat": 0, "build": 1.0},
	{"name": "tracksuit", "skin": Color(0.64, 0.58, 0.44), "shirt": Color(0.55, 0.12, 0.16), "pants": Color(0.45, 0.10, 0.14), "hair": Color(0.05, 0.05, 0.05), "hat": 0, "build": 1.12},
]

static var _mesh_cache: Dictionary = {}
static var _mat_cache: Dictionary = {}

var appearance: int = 0
var _hips: Node3D
var _torso: Node3D
var _head: Node3D
var _arm_l: Node3D
var _arm_r: Node3D
var _leg_l: Node3D
var _leg_r: Node3D
var _parts: Array[MeshInstance3D] = []

static func appearance_count() -> int:
	return APPEARANCES.size()

static func _mesh(sz: Vector3) -> BoxMesh:
	var key := "%s,%s,%s" % [sz.x, sz.y, sz.z]
	if not _mesh_cache.has(key):
		var bm := BoxMesh.new()
		bm.size = sz
		_mesh_cache[key] = bm
	return _mesh_cache[key]

static func _mat(col: Color) -> StandardMaterial3D:
	var key := col.to_html()
	if not _mat_cache.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = col.darkened(0.50)
		m.roughness = 0.92
		_mat_cache[key] = m
	return _mat_cache[key]

func setup(app_idx: int) -> void:
	appearance = clampi(app_idx, 0, APPEARANCES.size() - 1)
	for p in _parts:
		p.queue_free()
	_parts.clear()
	for c in get_children():
		c.queue_free()
	var a: Dictionary = APPEARANCES[appearance]
	var skin: Color = a["skin"]
	var shirt: Color = a["shirt"]
	var pants: Color = a["pants"]
	var hair: Color = a["hair"]
	var build := float(a["build"])
	var blood := Color(0.42, 0.05, 0.06)
	var blood_dark := Color(0.26, 0.03, 0.04)

	_hips = Node3D.new()
	_hips.position = Vector3(0.0, 0.92, 0.0)
	add_child(_hips)
	# Legs pivot at the hip, trousers + shoes in one part each
	_leg_l = _pivot(_hips, Vector3(-0.15 * build, 0.0, 0.0))
	_part(_leg_l, Vector3(0.19, 0.86, 0.22), pants, Vector3(0.0, -0.44, 0.0))
	_part(_leg_l, Vector3(0.20, 0.11, 0.32), Color(0.10, 0.10, 0.11), Vector3(0.0, -0.88, -0.05))
	_part(_leg_l, Vector3(0.20, 0.30, 0.23), blood_dark, Vector3(0.0, -0.62, -0.01))
	_leg_r = _pivot(_hips, Vector3(0.15 * build, 0.0, 0.0))
	_part(_leg_r, Vector3(0.19, 0.86, 0.22), pants.darkened(0.08), Vector3(0.0, -0.44, 0.0))
	_part(_leg_r, Vector3(0.20, 0.11, 0.32), Color(0.12, 0.11, 0.10), Vector3(0.0, -0.88, -0.05))
	# Torso: shirt, blood-soaked chest and side
	_torso = _pivot(_hips, Vector3(0.0, 0.06, 0.0))
	_part(_torso, Vector3(0.54 * build, 0.68, 0.32), shirt, Vector3(0.0, 0.34, 0.0))
	_part(_torso, Vector3(0.40 * build, 0.44, 0.06), blood, Vector3(0.05, 0.38, -0.17))
	_part(_torso, Vector3(0.22, 0.30, 0.06), blood_dark, Vector3(-0.16 * build, 0.16, -0.17))
	_part(_torso, Vector3(0.56 * build, 0.14, 0.34), pants, Vector3(0.0, 0.02, 0.0)) # belt/waist
	if appearance == 5: # office tie
		_part(_torso, Vector3(0.09, 0.42, 0.04), Color(0.45, 0.08, 0.12), Vector3(0.0, 0.40, -0.19))
	if appearance == 4: # courier delivery box on the back
		_part(_torso, Vector3(0.48, 0.52, 0.30), Color(0.12, 0.55, 0.26), Vector3(0.0, 0.36, 0.32))
	if appearance == 2: # school backpack
		_part(_torso, Vector3(0.40, 0.48, 0.22), Color(0.85, 0.55, 0.12), Vector3(0.0, 0.34, 0.28))
	# Head: pale skin, hair/hat, bloody face, dark eye band
	_head = _pivot(_torso, Vector3(0.0, 0.72, -0.02))
	_part(_head, Vector3(0.32, 0.36, 0.32), skin, Vector3(0.0, 0.18, 0.0))
	_part(_head, Vector3(0.34, 0.13, 0.34), hair, Vector3(0.0, 0.36, 0.01))
	_part(_head, Vector3(0.26, 0.09, 0.04), Color(0.05, 0.04, 0.04), Vector3(0.0, 0.22, -0.17))
	_part(_head, Vector3(0.20, 0.18, 0.04), blood, Vector3(0.06, 0.06, -0.17))
	match int(a["hat"]):
		1: # cap with brim
			_part(_head, Vector3(0.36, 0.10, 0.36), shirt.darkened(0.25), Vector3(0.0, 0.42, 0.0))
			_part(_head, Vector3(0.30, 0.04, 0.20), shirt.darkened(0.35), Vector3(0.0, 0.38, -0.26))
		2: # medic cap
			_part(_head, Vector3(0.34, 0.12, 0.34), Color(0.92, 0.94, 0.94), Vector3(0.0, 0.43, 0.0))
			_part(_head, Vector3(0.16, 0.05, 0.04), Color(0.80, 0.10, 0.12), Vector3(0.0, 0.43, -0.18))
		3: # headscarf
			_part(_head, Vector3(0.38, 0.20, 0.38), Color(0.55, 0.30, 0.42), Vector3(0.0, 0.38, 0.02))
	# Arms pivot at shoulders; sleeve + bloody forearm/hand
	_arm_l = _pivot(_torso, Vector3(-0.34 * build, 0.58, 0.0))
	_part(_arm_l, Vector3(0.17, 0.40, 0.19), shirt.darkened(0.06), Vector3(0.0, -0.20, 0.0))
	_part(_arm_l, Vector3(0.15, 0.38, 0.17), skin, Vector3(0.0, -0.56, 0.0))
	_part(_arm_l, Vector3(0.16, 0.16, 0.18), blood, Vector3(0.0, -0.78, 0.0))
	_arm_r = _pivot(_torso, Vector3(0.34 * build, 0.58, 0.0))
	_part(_arm_r, Vector3(0.17, 0.40, 0.19), shirt.darkened(0.12), Vector3(0.0, -0.20, 0.0))
	_part(_arm_r, Vector3(0.15, 0.38, 0.17), skin.darkened(0.07), Vector3(0.0, -0.56, 0.0))
	_part(_arm_r, Vector3(0.16, 0.16, 0.18), blood_dark, Vector3(0.0, -0.78, 0.0))
	scale = Vector3.ONE * (0.58 + build * 0.06)

func _pivot(parent: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	return n

func _part(parent: Node3D, sz: Vector3, col: Color, pos: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh(sz)
	mi.material_override = _mat(col)
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if (sz.y >= 0.35 and sz.z >= 0.12) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 90.0
	parent.add_child(mi)
	_parts.append(mi)

# mode: idle | walk | run | attack | hit ; phase desyncs the horde
func animate(mode: String, t: float, phase: float) -> void:
	if _hips == null:
		return
	var s := sin(t * 6.4 + phase)
	var c := cos(t * 6.4 + phase)
	match mode:
		"attack":
			var chop := sin(t * 11.0 + phase)
			_torso.rotation.x = -0.42 - 0.16 * absf(chop)
			_arm_l.rotation.x = -2.35 + chop * 0.85
			_arm_r.rotation.x = -2.35 - chop * 0.85
			_arm_l.rotation.z = 0.22
			_arm_r.rotation.z = -0.22
			_leg_l.rotation.x = 0.28
			_leg_r.rotation.x = -0.22
			_head.rotation.x = -0.18 + chop * 0.12
			_hips.position.y = 0.88 + absf(chop) * 0.05
		"run":
			_torso.rotation.x = -0.34
			_leg_l.rotation.x = s * 0.85
			_leg_r.rotation.x = -s * 0.85
			_arm_l.rotation.x = -1.55 + c * 0.45
			_arm_r.rotation.x = -1.55 - c * 0.45
			_arm_l.rotation.z = 0.30
			_arm_r.rotation.z = -0.30
			_head.rotation.z = s * 0.10
			_hips.position.y = 0.92 + absf(c) * 0.09
		"hit":
			_torso.rotation.x = 0.30
			_arm_l.rotation.x = -0.6
			_arm_r.rotation.x = -0.9
			_head.rotation.x = 0.35
			_hips.position.y = 0.90
		"idle":
			var sway := sin(t * 1.7 + phase)
			_torso.rotation.x = -0.16 + sway * 0.05
			_torso.rotation.z = sway * 0.06
			_arm_l.rotation.x = -0.85 + sway * 0.14
			_arm_r.rotation.x = -0.95 - sway * 0.14
			_leg_l.rotation.x = 0.06
			_leg_r.rotation.x = -0.06
			_head.rotation.z = sway * 0.14
			_hips.position.y = 0.92
		_: # walk: shambling, arms reaching for the victim
			_torso.rotation.x = -0.24 + c * 0.05
			_torso.rotation.z = s * 0.09
			_leg_l.rotation.x = s * 0.55
			_leg_r.rotation.x = -s * 0.55
			_arm_l.rotation.x = -1.38 + c * 0.28
			_arm_r.rotation.x = -1.48 - c * 0.28
			_arm_l.rotation.z = 0.26 + s * 0.08
			_arm_r.rotation.z = -0.26 + s * 0.08
			_head.rotation.z = s * 0.12
			_head.rotation.x = -0.10 + c * 0.06
			_hips.position.y = 0.92 + absf(s) * 0.045
