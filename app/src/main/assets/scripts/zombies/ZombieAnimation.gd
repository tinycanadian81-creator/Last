extends RefCounted
class_name ZombieAnimation

# Three-tier zombie rendering:
#   Tier 0: Animated ghoul_animation.glb pool (16/24/32 depending on quality) with hysteresis & sticky slots
#   Tier 1: Procedural low-poly humanoid silhouette ArrayMesh in MultiMesh (replaces BoxMesh cubes!)
#   Tier 2: Frozen distant instances beyond 160m (handled by caller skipping tick updates)

const CombatCls := preload("res://scripts/zombies/ZombieCombat.gd")
const PACK_FILES := [
	"zombie_patient_male", "zombie_patient_female", "zombie_patient_robe",
	"zombie_police_patrol", "zombie_police_riot", "zombie_civilian_winter",
	"zombie_civilian_woman", "zombie_civilian_grandma", "zombie_civilian_teen",
	"zombie_civilian_worker", "zombie_spetsnaz_assault", "zombie_spetsnaz_heavy",
]
static var _pack_scenes: Array = []
static func appearance_count() -> int:
	return PACK_FILES.size()
static func _pack_scene(idx: int) -> PackedScene:
	if _pack_scenes.is_empty():
		for f in PACK_FILES:
			_pack_scenes.append(load("res://models/zombies/%s.glb" % f))
	return _pack_scenes[idx % PACK_FILES.size()]
static var _diag_variants: Dictionary = {}
static func _z_xform_to(node: Node3D, ancestor: Node3D) -> Transform3D:
	var xf: Transform3D = node.transform
	var cur: Node = node.get_parent()
	while cur != null and cur != ancestor:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf
static func make_pack_zombie(idx: int) -> Node3D:
	var holder := Node3D.new()
	var inner: Node3D = _pack_scene(idx).instantiate()
	inner.rotation.y = PI # pack models face +Z; game forward is -Z
	holder.add_child(inner)
	# Hide floating pack details/props across ALL 12 zombie variants + detached meshes above head.
	var v_idx: int = idx % PACK_FILES.size()
	var hidden_nodes: Array[String] = []
	var bad_keys: Array[String] = ["_details", "shield", "riot", "baton", "weapon", "gun", "radio", "visor", "holster", "floating", "prop_"]
	var keep_keys: Array[String] = ["head", "hair", "face", "eye", "body", "skin", "shirt", "pant", "shoe", "arm", "leg", "hand", "foot", "torso"]
	for n in inner.find_children("*", "Node3D", true, false):
		var nd := n as Node3D
		var low: String = String(nd.name).to_lower()
		var is_bad := false
		for bk in bad_keys:
			if bk in low:
				is_bad = true
				break
		if is_bad:
			var keep := false
			for kk in keep_keys:
				if kk in low:
					keep = true
					break
			if not keep:
				nd.visible = false
				hidden_nodes.append(String(nd.name))
		elif nd is MeshInstance3D:
			var dmi := nd as MeshInstance3D
			if dmi.skin == null and dmi.mesh != null:
				var xf: Transform3D = _z_xform_to(dmi, inner)
				var ab: AABB = dmi.mesh.get_aabb()
				var min_y: float = 999.0
				for sx in [0.0, 1.0]:
					for sy in [0.0, 1.0]:
						for sz in [0.0, 1.0]:
							var wy: float = (xf * (ab.position + Vector3(ab.size.x * sx, ab.size.y * sy, ab.size.z * sz))).y
							if wy < min_y:
								min_y = wy
				if min_y > 1.82:
					dmi.visible = false
					hidden_nodes.append(String(dmi.name) + "=" + str(snappedf(min_y, 0.01)))
	if not _diag_variants.has(v_idx):
		_diag_variants[v_idx] = true
		if not hidden_nodes.is_empty():
			print("[ZombieDiag] v", v_idx, " ", PACK_FILES[v_idx], " hid=", hidden_nodes)
	for mi in inner.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		var mesh := (mi as MeshInstance3D).mesh
		if mesh != null:
			for si in mesh.get_surface_count():
				var m := mesh.surface_get_material(si)
				if m is StandardMaterial3D:
					var dup := (m as StandardMaterial3D).duplicate() as StandardMaterial3D
					dup.cull_mode = BaseMaterial3D.CULL_DISABLED
					dup.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
					dup.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_OPAQUE_ONLY
					dup.alpha_scissor_threshold = 0.0
					dup.albedo_color = Color(dup.albedo_color.r, dup.albedo_color.g, dup.albedo_color.b, 1.0)
					dup.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
					dup.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_OPAQUE_ONLY
					dup.roughness = 0.90
					(mi as MeshInstance3D).set_surface_override_material(si, dup)
		(mi as MeshInstance3D).visibility_range_end = 90.0
	return holder
static func pack_animation_player(holder: Node3D) -> AnimationPlayer:
	return holder.find_child("AnimationPlayer", true, false) as AnimationPlayer

const MAX_POOL_SLOTS := 32
const ENTER_DIST2 := 900.0 # 30m
const EXIT_DIST2 := 1936.0  # 44m
const BLOB_SLOT_START := 3  # Slots 0..2 reserved for Player & support Tigrs
const BOSS_BLOB_SLOT := 35

var pool_limit: int = 24
var _ghoul_pool: Array[Dictionary] = []
var _slot_to_zidx: Array[int] = []
var _boss_mesh: Node3D = null
var _hide_xf := Transform3D(Basis().scaled(Vector3(0.0001, 0.0001, 0.0001)), Vector3(0.0, -100.0, 0.0))

static func build_silhouette_mesh() -> ArrayMesh:
	# Low-poly clothed zombie silhouette: trousers, shirt, bloody chest, pale head.
	# Instance colour tints the whole figure per appearance.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_box(st, Vector3(-0.14, 0.40, 0.0), Vector3(0.18, 0.80, 0.20), Color(0.30, 0.33, 0.42))  # trouser leg
	_add_box(st, Vector3(0.14, 0.40, 0.02), Vector3(0.18, 0.80, 0.20), Color(0.26, 0.29, 0.38))
	_add_box(st, Vector3(0.0, 1.08, -0.05), Vector3(0.56, 0.68, 0.34), Color(0.72, 0.70, 0.66))  # shirt torso
	_add_box(st, Vector3(0.04, 1.12, -0.24), Vector3(0.36, 0.42, 0.05), Color(0.48, 0.07, 0.08)) # blood on chest
	_add_box(st, Vector3(-0.34, 1.15, -0.24), Vector3(0.16, 0.18, 0.50), Color(0.62, 0.58, 0.46)) # arm reaching
	_add_box(st, Vector3(0.34, 1.13, -0.26), Vector3(0.16, 0.18, 0.52), Color(0.58, 0.54, 0.42))
	_add_box(st, Vector3(-0.34, 1.15, -0.52), Vector3(0.15, 0.15, 0.12), Color(0.45, 0.06, 0.07)) # bloody hand
	_add_box(st, Vector3(0.34, 1.13, -0.55), Vector3(0.15, 0.15, 0.12), Color(0.45, 0.06, 0.07))
	_add_box(st, Vector3(0.0, 1.60, -0.10), Vector3(0.32, 0.34, 0.32), Color(0.74, 0.68, 0.55))   # pale head
	_add_box(st, Vector3(0.0, 1.79, -0.08), Vector3(0.34, 0.10, 0.34), Color(0.18, 0.14, 0.10))   # hair
	st.generate_normals()
	return st.commit()

static func _add_box(st: SurfaceTool, center: Vector3, sz: Vector3, col: Color) -> void:
	var h := sz * 0.5
	var p := [
		center + Vector3(-h.x, -h.y, -h.z),
		center + Vector3( h.x, -h.y, -h.z),
		center + Vector3( h.x,  h.y, -h.z),
		center + Vector3(-h.x,  h.y, -h.z),
		center + Vector3(-h.x, -h.y,  h.z),
		center + Vector3( h.x, -h.y,  h.z),
		center + Vector3( h.x,  h.y,  h.z),
		center + Vector3(-h.x,  h.y,  h.z),
	]
	var quads := [
		[4, 5, 6, 7], [1, 0, 3, 2], [0, 4, 7, 3],
		[5, 1, 2, 6], [7, 6, 2, 3], [0, 1, 5, 4],
	]
	for q in quads:
		st.set_color(col); st.add_vertex(p[q[0]])
		st.set_color(col); st.add_vertex(p[q[1]])
		st.set_color(col); st.add_vertex(p[q[2]])
		st.set_color(col); st.add_vertex(p[q[0]])
		st.set_color(col); st.add_vertex(p[q[2]])
		st.set_color(col); st.add_vertex(p[q[3]])

func init_pool(parent: Node3D, initial_limit: int) -> void:
	pool_limit = clampi(initial_limit, 8, MAX_POOL_SLOTS)
	_ghoul_pool.clear()
	_slot_to_zidx.clear()
	for i in MAX_POOL_SLOTS:
		var g := make_pack_zombie(i % PACK_FILES.size())
		g.visible = false
		parent.add_child(g)
		_ghoul_pool.append({"node": g, "ap": pack_animation_player(g), "cur_anim": "", "appearance": i % PACK_FILES.size(), "parent": parent})
		_slot_to_zidx.append(-1)

func set_pool_limit(limit: int) -> void:
	pool_limit = clampi(limit, 8, MAX_POOL_SLOTS)

func _release_slot(s: int, zombies: Array[Dictionary], effects: Node = null, clear_flag: bool = true) -> int:
	if s < 0 or s >= _slot_to_zidx.size():
		return -1
	var zi := _slot_to_zidx[s]
	_slot_to_zidx[s] = -1
	if clear_flag and zi >= 0 and zi < zombies.size():
		zombies[zi]["in_tier0"] = false
	if s < _ghoul_pool.size():
		var item: Dictionary = _ghoul_pool[s]
		var gn: Node3D = item["node"]
		gn.visible = false
		item["cur_anim"] = ""
	if effects != null and effects.has_method("clear_blob_shadow"):
		effects.clear_blob_shadow(BLOB_SLOT_START + s)
	return zi

func release_excess_slots(zombies: Array[Dictionary], effects: Node = null) -> Array[int]:
	var released: Array[int] = []
	var active_slots := mini(pool_limit, _ghoul_pool.size())
	for s in range(active_slots, _slot_to_zidx.size()):
		var zi := _release_slot(s, zombies, effects, true)
		if zi >= 0:
			released.append(zi)
	return released

func clear_boss(effects: Node = null) -> void:
	if _boss_mesh != null and is_instance_valid(_boss_mesh):
		_boss_mesh.queue_free()
		_boss_mesh = null
	if effects != null and effects.has_method("clear_blob_shadow"):
		effects.clear_blob_shadow(BOSS_BLOB_SLOT)
	for s in _slot_to_zidx.size():
		_slot_to_zidx[s] = -1
		var item: Dictionary = _ghoul_pool[s]
		var gn: Node3D = item["node"]
		gn.visible = false
		item["cur_anim"] = ""
		if effects != null and effects.has_method("clear_blob_shadow"):
			effects.clear_blob_shadow(BLOB_SLOT_START + s)

func ensure_boss_visual(parent: Node3D, pos: Vector3) -> void:
	if _boss_mesh != null and is_instance_valid(_boss_mesh):
		_boss_mesh.queue_free()
	var g := make_pack_zombie(11) # spetsnaz heavy, scaled up as boss
	g.scale = Vector3(2.2, 2.4, 2.2)
	var bap := pack_animation_player(g)
	if bap != null:
		bap.play("Take 001")
	g.position = Vector3(pos.x, 0.0, pos.z)
	parent.add_child(g)
	_boss_mesh = g

func remove_boss_visual(effects: Node = null) -> void:
	if _boss_mesh != null and is_instance_valid(_boss_mesh):
		_boss_mesh.queue_free()
		_boss_mesh = null
	if effects != null and effects.has_method("clear_blob_shadow"):
		effects.clear_blob_shadow(BOSS_BLOB_SLOT)

func update_boss(z: Dictionary, t: float, effects: Node) -> void:
	if _boss_mesh != null and is_instance_valid(_boss_mesh):
		var zp: Vector3 = z["pos"]
		_boss_mesh.position = Vector3(zp.x, 0.0, zp.z)
		_boss_mesh.rotation.y = float(z["yaw"])
		var bap := pack_animation_player(_boss_mesh)
		if bap != null:
			if not bap.is_playing():
				bap.play("Take 001")
			bap.speed_scale = 1.7 if String(z.get("anim_intent", "run")) == "attack" else 1.25
		if effects != null and effects.has_method("update_blob_shadow"):
			effects.update_blob_shadow(BOSS_BLOB_SLOT, zp, float(z["yaw"]), 3.0, 3.4)

var lod_mms: Array = []
var _lod_counts: Array[int] = []
func begin_lod_frame() -> void:
	_lod_counts.clear()
	for i in lod_mms.size():
		_lod_counts.append(0)
func end_lod_frame() -> void:
	for i in lod_mms.size():
		(lod_mms[i] as MultiMesh).visible_instance_count = _lod_counts[i]
func hide_lod_instance(z: Dictionary) -> void:
	var v := int(z.get("lod_variant", -1))
	var slot := int(z.get("lod_slot", -1))
	if v >= 0 and v < lod_mms.size() and slot >= 0:
		(lod_mms[v] as MultiMesh).set_instance_transform(slot, _hide_xf)
	z["lod_slot"] = -1
func update_multimesh_instance(z: Dictionary, t: float) -> void:
	var variant := int(z.get("appearance", 0)) % PACK_FILES.size()
	if variant >= lod_mms.size():
		return
	var mm: MultiMesh = lod_mms[variant]
	var idx := _lod_counts[variant]
	if idx >= mm.instance_count:
		return
	_lod_counts[variant] = idx + 1
	z["lod_variant"] = variant
	z["lod_slot"] = idx
	var kind := String(z["kind"])
	var arch := CombatCls.get_archetype(kind)
	var sc: Vector3 = arch["scale"]
	var pos: Vector3 = z["pos"]
	var bob := absf(sin(t * 7.2 + float(z["phase"]))) * 0.07
	var lean := 0.14 if kind == "fast" else (sin(t * 7.2 + float(z["phase"])) * 0.07)
	var hit_f := float(z["hit_flash"])
	var col: Color = (z["col"] as Color).lerp(Color(0.92, 0.90, 0.88, 1.0), 0.72)
	col.a = 1.0
	if hit_f > 0.0:
		col = col.lerp(Color(1.0, 0.92, 0.72), clampf(hit_f / 0.14, 0.0, 0.85))
	elif kind == "exploder":
		var pulse := 0.5 + 0.5 * sin(t * 9.0 + float(z["phase"]))
		col = col.lerp(Color(1.0, 0.85, 0.25), pulse * 0.45)
	var xf := Transform3D((Basis(Vector3.UP, float(z["yaw"])) * Basis(Vector3.RIGHT, -lean)).scaled(sc * 0.84), Vector3(pos.x, bob, pos.z))
	mm.set_instance_transform(idx, xf)
	col.a = 1.0
	mm.set_instance_color(idx, col)

func update_tier0_pool(zombies: Array[Dictionary], nearby: Array[Dictionary], p_pos: Vector3, effects: Node, t: float = 0.0) -> void:
	var active_slots := mini(pool_limit, _ghoul_pool.size())
	if active_slots <= 0:
		for s in _slot_to_zidx.size():
			_release_slot(s, zombies, effects, true)
		return

	# Release slots whose index exceeds active_slots, zombie died/invalid, duplicate, or moved past EXIT_DIST2 (hysteresis!)
	var claimed: Dictionary = {}
	for s in _slot_to_zidx.size():
		if s >= active_slots:
			_release_slot(s, zombies, effects, true)
			continue
		var zi := _slot_to_zidx[s]
		if zi >= 0:
			if zi >= zombies.size():
				_release_slot(s, zombies, effects, false)
				continue
			if claimed.has(zi):
				_release_slot(s, zombies, effects, false)
				continue
			var z: Dictionary = zombies[zi]
			var zp: Vector3 = z["pos"]
			var d2 := (zp.x - p_pos.x) * (zp.x - p_pos.x) + (zp.z - p_pos.z) * (zp.z - p_pos.z)
			if not bool(z["alive"]) or String(z["kind"]) == "boss" or d2 > EXIT_DIST2:
				_release_slot(s, zombies, effects, true)
			else:
				z["in_tier0"] = true
				claimed[zi] = s

	# Sort candidates by distance and fill free slots (enter threshold ENTER_DIST2)
	nearby.sort_custom(func(a, b): return float(a["d2"]) < float(b["d2"]))
	var free_slot := 0
	for entry in nearby:
		if float(entry["d2"]) > ENTER_DIST2:
			break
		var zi := int(entry["idx"])
		if claimed.has(zi):
			continue
		while free_slot < active_slots and _slot_to_zidx[free_slot] >= 0:
			free_slot += 1
		if free_slot >= active_slots:
			break
		_slot_to_zidx[free_slot] = zi
		claimed[zi] = free_slot
		zombies[zi]["in_tier0"] = true
		free_slot += 1

	# Sync transforms, animations, MultiMesh hiding, and contact blob shadows
	for s in active_slots:
		var pool_item: Dictionary = _ghoul_pool[s]
		var gn: Node3D = pool_item["node"]
		var zi := _slot_to_zidx[s]
		if zi < 0:
			gn.visible = false
			if effects != null and effects.has_method("clear_blob_shadow"):
				effects.clear_blob_shadow(BLOB_SLOT_START + s)
			continue
		var z: Dictionary = zombies[zi]
		var zpos: Vector3 = z["pos"]
		var arch := CombatCls.get_archetype(String(z["kind"]))
		gn.visible = true
		# Zombie shamble (reference walk): body sway, lurch, head-side tilt.
		var ph := float(z["phase"])
		gn.position = Vector3(zpos.x, absf(sin(t * 3.1 + ph * 9.0)) * 0.06, zpos.z)
		gn.rotation.y = float(z["yaw"]) + sin(t * 1.7 + ph * 5.0) * 0.08
		gn.rotation.z = sin(t * 3.1 + ph * 9.0) * 0.10
		gn.rotation.x = 0.12 + sin(t * 2.3 + ph * 7.0) * 0.05
		var sc: Vector3 = arch["scale"]
		var hit_f := float(z["hit_flash"])
		if hit_f > 0.0:
			gn.scale = sc * (1.0 + 0.12 * (hit_f / 0.14))
		else:
			gn.scale = sc
		var app_idx := int(z.get("appearance", 0)) % PACK_FILES.size()
		if int(pool_item.get("appearance", -1)) != app_idx:
			var parent_node: Node = pool_item.get("parent", gn.get_parent())
			var fresh := make_pack_zombie(app_idx)
			fresh.position = gn.position
			fresh.rotation.y = gn.rotation.y
			fresh.scale = gn.scale
			parent_node.add_child(fresh)
			gn.queue_free()
			gn = fresh
			pool_item["node"] = fresh
			pool_item["ap"] = pack_animation_player(fresh)
			pool_item["appearance"] = app_idx
			pool_item["cur_anim"] = ""
		var want_anim := String(z.get("anim_intent", "walk"))
		var ap: AnimationPlayer = pool_item.get("ap", null)
		if ap != null and is_instance_valid(ap):
			if not ap.is_playing() or String(pool_item.get("cur_anim", "")) == "":
				ap.play("Take 001")
				ap.seek(fmod(float(z["phase"]) * 1.37, 7.0), true)
			ap.speed_scale = (2.1 if want_anim == "attack" else (1.7 if want_anim == "reach" else (1.55 if want_anim == "run" else (0.55 if want_anim == "idle" else 1.05)))) * (0.85 + fposmod(float(z["phase"]) * 0.37, 0.4))
			_apply_arm_reach(pool_item, gn, want_anim, t, float(z["phase"]))
		pool_item["cur_anim"] = want_anim
		hide_lod_instance(z)
		if effects != null and effects.has_method("update_blob_shadow"):
			var bsz := float(z["r"]) * 2.0
			effects.update_blob_shadow(BLOB_SLOT_START + s, zpos, float(z["yaw"]), bsz, bsz)

func _apply_arm_reach(pool_item: Dictionary, gn: Node3D, want_anim: String, t: float, phase: float) -> void:
	# Procedural arm override on top of Take 001: arms stretch toward the
	# vehicle while reaching, and chop down alternately while attacking.
	if want_anim == "idle":
		return
	var skel: Skeleton3D = pool_item.get("skel", null)
	if skel == null or not is_instance_valid(skel):
		skel = gn.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D if gn.find_children("*", "Skeleton3D", true, false).size() > 0 else null
		pool_item["skel"] = skel
		var arms: Array[int] = []
		if skel != null:
			for bi in skel.get_bone_count():
				var bn := skel.get_bone_name(bi)
				if "UpperArm" in bn or "Forearm" in bn:
					arms.append(bi)
		pool_item["arm_bones"] = arms
	if skel == null:
		return
	var ap: AnimationPlayer = pool_item.get("ap", null)
	if ap != null:
		ap.advance(0.0)
	var arms2: Array = pool_item.get("arm_bones", [])
	for ai in arms2.size():
		var bi: int = arms2[ai]
		var is_left := ai % 2 == 0
		var chop := 0.0
		if want_anim == "attack":
			chop = sin(t * 9.0 + phase * 7.0 + (0.0 if is_left else PI)) * 0.85
		var reach := (-1.85 if want_anim in ["reach", "attack"] else -1.35) + chop
		var cur := skel.get_bone_pose_rotation(bi)
		var extra := Quaternion(Vector3.RIGHT, reach)
		skel.set_bone_pose_rotation(bi, cur * extra)
