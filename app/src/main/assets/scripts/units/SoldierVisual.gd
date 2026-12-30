extends Node3D
class_name SoldierVisual

## Single-rig soldier visual powered by fsb.glb + retargeted Mixamo rifle FBX
## clips (imported natively by Godot 4.8 ufbx). Maps Mixamo bone names cleanly
## to fsb.glb's Sketchfab-suffixed Mixamo bones (mixamorig:*_47/_64) using
## model-space rest-compensated rotation tracks only (never Hips position).

const POSES := {
	"walk": ["Soldier_Walk_Parade", "AK74M_Walk_Parade", 0.0],
	"guard": ["Soldier_HQ_Guard", "AK74M_HQ_Guard", 0.0],
	"kneel": ["Soldier_Ural_Kneel", "AK74M_Ural_Kneel", 0.18],
	"carry": ["Soldier_Carry_Crate", "AK74M_Carry_Crate", 0.0],
	"inspect": ["Soldier_BMP_Inspect", "AK74M_BMP_Inspect", 0.0],
	"repair": ["Soldier_Ural_Repair", "AK74M_Ural_Repair", 0.0],
	"lean": ["Soldier_Barracks_Lean", "AK74M_Barracks_Lean", 0.02],
	"stop": ["Soldier_Checkpoint_Stop", "AK74M_Checkpoint_Stop", 0.0],
}

const FSB_PATH := "res://models/soldier2/fsb.glb"
# Measured by CPU skinning the posed fsb mesh (idle_aim): boots at
# y=0.045, helmet top y=1.726 at scale 1.0 with the old +0.05 body
# lift, i.e. 1.68 m tall. SCALE 1.02 with the lift removed puts
# boots on y=0 and the helmet at ~1.71 m -- under the T-72 turret
# roof (1.71 m in game; hull roof is 1.33 m, the tank is squashed
# 0.62 vertically, so no 1.7 m soldier fits under the hull roof).
# ONE scale for every spawn path (squad, base garrison, convoy
# guards); the old 0.94/0.88 split made 1.58 m / 1.48 m soldiers.
const SCALE := 1.02
const HEIGHT_M := 1.71
const MODEL_TOP_M := 1.726
const MIXAMO_DIR := "res://models/animations/mixamo/"
const MIXAMO_FILES := [
	["idle", "idle.fbx", true],
	["idle_aim", "idle_aiming.fbx", true],
	["crouch_idle", "idle_crouching.fbx", true],
	["crouch_aim", "idle_crouching_aiming.fbx", true],
	["walk", "walk_forward.fbx", true],
	["crouch_walk", "walk_crouching_forward.fbx", true],
	["run", "run_forward.fbx", true],
	["sprint", "sprint_forward.fbx", true],
	["fire", "firing_rifle.fbx", true],
	["fire_alt", "firing_rifle_alt.fbx", true],
	["reload", "reloading.fbx", false],
	["reload_alt", "reload.fbx", false],
	["death", "death_front.fbx", false],
]
const MAG_CAPACITY := 18

static var _fsb_scene: PackedScene = null
static var _mixamo_lib: AnimationLibrary = null
static var _mixamo_loaded: bool = false
static var _mixamo_clips: Array[String] = []
static var _reload_len: float = 2.0
static var _camo_mat: StandardMaterial3D = null
static var _diag_logged: bool = false

var current_pose: String = "walk"
var rifle_mode: String = "ready"

var _body: Node3D
var _model: Node3D
var _ap: AnimationPlayer
var _skel: Skeleton3D
var _gun_node: Node3D
var _crate_holder: Node3D
var _muzzle: Node3D

var _phase: float = 0.0
var _idle_time: float = 0.0
var _recoil: float = 0.0
var _transition: float = 0.0
var _reload_timer: float = 0.0
var _shots_in_mag: int = 0
var _cur_clip: String = ""

func _init() -> void:
	name = "SoldierVisual"
	scale = Vector3.ONE * SCALE
	_body = Node3D.new()
	_body.name = "Body"
	_body.rotation.y = PI
	add_child(_body)

	_crate_holder = Node3D.new()
	_crate_holder.name = "CrateHolder"
	add_child(_crate_holder)

	_muzzle = Node3D.new()
	_muzzle.name = "Muzzle"
	_muzzle.position = Vector3(0.24, 1.24, -0.82)
	add_child(_muzzle)

	_model = _build_soldier_once()
	if _model != null:
		_body.add_child(_model)

	var crate := MilitaryBaseModel.duplicate_reference_node("MilitaryCrate_Carried")
	if crate != null:
		var carry_xf := MilitaryBaseModel.reference_node_transform("Soldier_Carry_Crate")
		var crate_xf := MilitaryBaseModel.reference_node_transform("MilitaryCrate_Carried")
		crate.transform = Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO) * (carry_xf.affine_inverse() * crate_xf)
		_configure_meshes(crate)
		_crate_holder.add_child(crate)

	set_pose("walk", true)

static func _transform_to_ancestor(node: Node3D, ancestor: Node3D) -> Transform3D:
	var xf: Transform3D = node.transform
	var cur: Node = node.get_parent()
	while cur != null and cur != ancestor:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf

static func _norm_bone(raw: String) -> String:
	var s: String = raw.to_lower()
	var idx_colon: int = s.find("mixamorig:")
	if idx_colon >= 0:
		s = s.substr(idx_colon + 10)
	else:
		var idx_us: int = s.find("mixamorig_")
		if idx_us >= 0:
			s = s.substr(idx_us + 10)
	var u: int = s.rfind("_")
	if u > 0:
		var tail: String = s.substr(u + 1)
		if tail.is_valid_int():
			s = s.substr(0, u)
	var out: String = ""
	for ci in s.length():
		var ch: String = s.substr(ci, 1)
		if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9"):
			out += ch
	return out

static func _build_bone_lookup(skel: Skeleton3D) -> Dictionary:
	var map: Dictionary = {}
	if skel == null:
		return map
	for i in skel.get_bone_count():
		var bn: String = skel.get_bone_name(i)
		var key: String = _norm_bone(bn)
		if key != "" and not map.has(key):
			map[key] = i
	return map

static func _retarget_mixamo_anim(src_anim: Animation, src_inst: Node3D, src_skel: Skeleton3D, dst_inst: Node3D, dst_skel: Skeleton3D, dst_skel_rel: String, dst_lookup: Dictionary, loop_it: bool) -> Dictionary:
	# Absolute-orientation retarget, sampled at 30 fps from the source
	# tracks. The old delta-from-rest formula preserved the fsb rig's
	# baked rest bend on top of every Mixamo clip, so soldiers walked and
	# aimed hunched like monsters with the rifle sideways. Here each dst
	# bone gets the same model-space orientation as the source bone:
	#   G_dst = dst_skel_q^-1 * src_skel_q * G_src
	# and the local track rotation is parent_desired^-1 * G_dst.
	var dst := Animation.new()
	dst.length = maxf(0.05, src_anim.length)
	dst.loop_mode = Animation.LOOP_LINEAR if loop_it else Animation.LOOP_NONE
	if src_skel == null or dst_skel == null:
		return {"anim": dst, "mapped": 0}

	var src_lookup: Dictionary = _build_bone_lookup(src_skel)
	var src_skel_q: Quaternion = _transform_to_ancestor(src_skel, src_inst).basis.orthonormalized().get_rotation_quaternion()
	var dst_skel_q: Quaternion = _transform_to_ancestor(dst_skel, dst_inst).basis.orthonormalized().get_rotation_quaternion()
	var map_q: Quaternion = dst_skel_q.inverse() * src_skel_q

	# Source rotation track per normalized bone key + hips position track.
	var src_rot_track: Dictionary = {}
	var src_pos_track: int = -1
	for ti in src_anim.get_track_count():
		var tp: String = String(src_anim.track_get_path(ti))
		var colon: int = tp.find(":")
		if colon < 0:
			continue
		var key: String = _norm_bone(tp.substr(colon + 1))
		if src_anim.track_get_type(ti) == Animation.TYPE_ROTATION_3D:
			src_rot_track[key] = ti
		elif src_anim.track_get_type(ti) == Animation.TYPE_POSITION_3D and key == "hips":
			src_pos_track = ti

	# Dst bones in parent-first order.
	var order: Array[int] = []
	var placed: Dictionary = {}
	var guard: int = 0
	while order.size() < dst_skel.get_bone_count() and guard < 10000:
		guard += 1
		for di in dst_skel.get_bone_count():
			if placed.has(di):
				continue
			var p: int = dst_skel.get_bone_parent(di)
			if p < 0 or placed.has(p):
				placed[di] = true
				order.append(di)

	# Create dst tracks for mapped bones.
	var dst_track: Dictionary = {}
	var mapped: int = 0
	for di in order:
		var key: String = _norm_bone(dst_skel.get_bone_name(di))
		if src_lookup.has(key) and src_rot_track.has(key):
			var dt_idx: int = dst.add_track(Animation.TYPE_ROTATION_3D)
			dst.track_set_path(dt_idx, NodePath(dst_skel_rel + ":" + dst_skel.get_bone_name(di)))
			dst_track[di] = dt_idx
			mapped += 1
	var hips_di: int = int(dst_lookup.get("hips", -1))
	var hips_pos_track: int = -1
	var hips_ratio: float = 1.0
	var hips_parent_rest := Transform3D.IDENTITY
	if hips_di >= 0 and src_pos_track >= 0 and src_lookup.has("hips"):
		hips_pos_track = dst.add_track(Animation.TYPE_POSITION_3D)
		dst.track_set_path(hips_pos_track, NodePath(dst_skel_rel + ":" + dst_skel.get_bone_name(hips_di)))
		var src_hips_rest_len: float = src_skel.get_bone_global_rest(int(src_lookup["hips"])).origin.length()
		var dst_hips_rest_len: float = dst_skel.get_bone_global_rest(hips_di).origin.length()
		if src_hips_rest_len > 0.001:
			hips_ratio = dst_hips_rest_len / src_hips_rest_len
		var hp: int = dst_skel.get_bone_parent(hips_di)
		if hp >= 0:
			hips_parent_rest = dst_skel.get_bone_global_rest(hp)

	var fps: float = 30.0
	var steps: int = maxi(1, int(ceil(dst.length * fps)))
	var hips_start := Vector3.ZERO
	if src_pos_track >= 0:
		hips_start = src_anim.position_track_interpolate(src_pos_track, 0.0)
	for step in steps + 1:
		var t: float = minf(dst.length, float(step) / fps)
		# Source global orientations (skeleton space), parent-first by index
		# chain recursion with memo.
		var src_global: Dictionary = {}
		for key in src_lookup.keys():
			_src_global_q(src_skel, src_lookup, src_rot_track, src_anim, t, String(key), src_global)
		var dst_desired: Dictionary = {}
		for di in order:
			var key: String = _norm_bone(dst_skel.get_bone_name(di))
			var g: Quaternion
			if dst_track.has(di) and src_global.has(key):
				g = (map_q * (src_global[key] as Quaternion)).normalized()
			else:
				g = dst_skel.get_bone_global_rest(di).basis.orthonormalized().get_rotation_quaternion()
			dst_desired[di] = g
			if dst_track.has(di):
				var p: int = dst_skel.get_bone_parent(di)
				var g_parent: Quaternion = (dst_desired[p] as Quaternion) if p >= 0 else Quaternion.IDENTITY
				var q_local: Quaternion = (g_parent.inverse() * g).normalized()
				dst.rotation_track_insert_key(int(dst_track[di]), t, q_local)
		if hips_pos_track >= 0:
			var sp: Vector3 = src_anim.position_track_interpolate(src_pos_track, t)
			if loop_it:
				# Strip root motion: locomotion clips travel forward in
				# +Z; the squad node already moves the soldier.
				sp.x = hips_start.x
				sp.z = hips_start.z
			var desired_origin: Vector3 = (map_q * sp) * hips_ratio
			var local_pos: Vector3 = hips_parent_rest.affine_inverse() * desired_origin
			dst.position_track_insert_key(hips_pos_track, t, local_pos)
	return {"anim": dst, "mapped": mapped}

static func _src_global_q(src_skel: Skeleton3D, src_lookup: Dictionary, src_rot_track: Dictionary, src_anim: Animation, t: float, key: String, memo: Dictionary) -> Quaternion:
	if memo.has(key):
		return memo[key]
	var si: int = int(src_lookup[key])
	var q_local: Quaternion
	if src_rot_track.has(key):
		q_local = src_anim.rotation_track_interpolate(int(src_rot_track[key]), t).normalized()
	else:
		q_local = src_skel.get_bone_rest(si).basis.orthonormalized().get_rotation_quaternion()
	var p: int = src_skel.get_bone_parent(si)
	var g: Quaternion = q_local
	if p >= 0:
		var pkey: String = _norm_bone(src_skel.get_bone_name(p))
		if src_lookup.has(pkey):
			g = (_src_global_q(src_skel, src_lookup, src_rot_track, src_anim, t, pkey, memo) * q_local).normalized()
	memo[key] = g
	return g

static func _ensure_mixamo_lib(dst_inst: Node3D, dst_skel: Skeleton3D, dst_ap: AnimationPlayer) -> void:
	if _mixamo_loaded:
		return
	_mixamo_loaded = true
	_mixamo_lib = AnimationLibrary.new()
	_mixamo_clips.clear()

	if dst_skel == null or dst_ap == null:
		return
	var root_node: Node = dst_ap.get_node_or_null(dst_ap.root_node)
	if root_node == null:
		root_node = dst_inst
	var dst_skel_rel: String = String(root_node.get_path_to(dst_skel))
	var dst_lookup: Dictionary = _build_bone_lookup(dst_skel)

	var sample_mapped: int = 0
	var sample_name: String = ""
	for entry in MIXAMO_FILES:
		var clip_key: String = String(entry[0])
		var fname: String = String(entry[1])
		var loop_it: bool = bool(entry[2])
		var full_path: String = MIXAMO_DIR + fname
		if not ResourceLoader.exists(full_path):
			continue
		var ps := load(full_path) as PackedScene
		if ps == null:
			continue
		var src_inst := ps.instantiate() as Node3D
		if src_inst == null:
			continue
		var src_ap := src_inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if src_ap == null:
			src_inst.free()
			continue
		var src_skels: Array[Node] = src_inst.find_children("*", "Skeleton3D", true, false)
		var src_skel: Skeleton3D = (src_skels[0] as Skeleton3D) if not src_skels.is_empty() else null

		var best_anim: Animation = null
		var best_len: float = -1.0
		for aname in src_ap.get_animation_list():
			var as_str: String = String(aname)
			if as_str.to_upper() == "RESET":
				continue
			var ca: Animation = src_ap.get_animation(as_str)
			if ca != null and ca.length > best_len:
				best_len = ca.length
				best_anim = ca

		if best_anim != null:
			var res: Dictionary = _retarget_mixamo_anim(best_anim, src_inst, src_skel, dst_inst, dst_skel, dst_skel_rel, dst_lookup, loop_it)
			var mapped: int = int(res["mapped"])
			if mapped >= 6:
				var out_anim := res["anim"] as Animation
				_mixamo_lib.add_animation(clip_key, out_anim)
				_mixamo_clips.append(clip_key)
				if clip_key == "reload" or (clip_key == "reload_alt" and _reload_len <= 0.1):
					_reload_len = maxf(0.8, out_anim.length)
				if sample_name == "":
					sample_name = clip_key
					sample_mapped = mapped
		src_inst.free()

	if not _diag_logged:
		_diag_logged = true
		print("[SoldierVisual] mixamo_clips=", _mixamo_clips, " bones_mapped=", sample_mapped, " sample=", sample_name, " skel_rel=", dst_skel_rel, " dst_bones=", dst_skel.get_bone_count(), " reload_len=", snappedf(_reload_len, 0.01))

func _build_soldier_once() -> Node3D:
	if _fsb_scene == null:
		_fsb_scene = load(FSB_PATH) as PackedScene
	if _fsb_scene == null:
		return null
	var inst := _fsb_scene.instantiate() as Node3D
	_configure_meshes(inst)

	var skels := inst.find_children("*", "Skeleton3D", true, false)
	if not skels.is_empty():
		_skel = skels[0] as Skeleton3D

	_gun_node = inst.find_child("Gun_99", true, false) as Node3D
	if _gun_node != null and _skel != null:
		var hand_idx: int = -1
		for i in _skel.get_bone_count():
			var bnl: String = _norm_bone(_skel.get_bone_name(i))
			if bnl == "righthand":
				hand_idx = i
				break
		if hand_idx >= 0:
			var hand_bone: String = _skel.get_bone_name(hand_idx)
			var hand_in_inst: Transform3D = _transform_to_ancestor(_skel, inst) * _skel.get_bone_global_rest(hand_idx)
			var gun_in_inst: Transform3D = _transform_to_ancestor(_gun_node, inst)
			var att := BoneAttachment3D.new()
			att.name = "RightHandGunAttachment"
			att.bone_name = hand_bone
			_skel.add_child(att)
			var old_parent: Node = _gun_node.get_parent()
			if old_parent != null:
				old_parent.remove_child(_gun_node)
			_gun_node.owner = null
			att.add_child(_gun_node)
			_gun_node.transform = hand_in_inst.affine_inverse() * gun_in_inst

	var rifle_node := inst.find_child("WZ96 Beryl", true, false) as Node3D
	if rifle_node != null:
		rifle_node.visible = false

	_ap = inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if _ap == null:
		_ap = AnimationPlayer.new()
		inst.add_child(_ap)
	_ap.root_node = _ap.get_path_to(inst)

	_ensure_mixamo_lib(inst, _skel, _ap)
	if _mixamo_lib != null and not _ap.has_animation_library("mixamo"):
		_ap.add_animation_library("mixamo", _mixamo_lib)

	_play_clip("idle", 0.0)
	return inst

func _has_clip(key: String) -> bool:
	return _ap != null and _ap.has_animation("mixamo/" + key)

func _pick_first(keys: Array[String]) -> String:
	for k in keys:
		if _has_clip(k):
			return k
	return ""

func _play_clip(key: String, blend: float = 0.16) -> void:
	if _ap == null or key == "":
		return
	var full: String = "mixamo/" + key
	if not _ap.has_animation(full):
		return
	if _cur_clip != full or not _ap.is_playing():
		_ap.play(full, blend)
		_cur_clip = full

func _configure_meshes(node: Node, camo: bool = false) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if camo:
			if _camo_mat == null:
				_camo_mat = StandardMaterial3D.new()
				_camo_mat.albedo_texture = load("res://textures/camo_emr.jpg")
				_camo_mat.uv1_triplanar = true
				_camo_mat.uv1_world_triplanar = true
				_camo_mat.uv1_scale = Vector3(5.0, 5.0, 5.0)
				_camo_mat.roughness = 0.9
			mi.material_override = _camo_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		mi.visibility_range_end = 110.0
		mi.visibility_range_end_margin = 12.0
	for child in node.get_children():
		_configure_meshes(child, camo)

func set_pose(pose_name: String, instant: bool = false) -> void:
	if not POSES.has(pose_name):
		pose_name = "walk"
	if pose_name != current_pose and not instant:
		_transition = 1.0
	current_pose = pose_name
	if _model != null:
		var spec: Array = POSES[pose_name]
		_model.position = Vector3(0.0, float(spec[2]), 0.0)
	_crate_holder.visible = pose_name == "carry"

func set_rifle_mode(mode: String) -> void:
	if mode in ["slung", "ready", "aim"]:
		rifle_mode = mode

func trigger_reload() -> void:
	if _reload_timer <= 0.0:
		_reload_timer = _reload_len
		_shots_in_mag = 0

func play_recoil() -> void:
	_recoil = 1.0
	_shots_in_mag += 1
	if _shots_in_mag >= MAG_CAPACITY and _reload_timer <= 0.0:
		trigger_reload()

func get_muzzle_global() -> Vector3:
	return _muzzle.global_position

func has_rifle() -> bool:
	return _gun_node != null

func animate(dt: float, speed: float, mode: String, phase_offset: float = 0.0) -> void:
	_idle_time += dt
	_recoil = maxf(0.0, _recoil - dt * 7.5)
	_transition = maxf(0.0, _transition - dt * 4.5)
	if _reload_timer > 0.0:
		_reload_timer = maxf(0.0, _reload_timer - dt)
	if mode == "reload" and _reload_timer <= 0.0:
		trigger_reload()

	var kneeling: bool = (current_pose == "kneel")
	var want_clip: String = ""
	if mode == "death":
		want_clip = _pick_first(["death", "idle"])
	elif _reload_timer > 0.0:
		want_clip = _pick_first(["reload", "reload_alt", "idle_aim", "idle"])
	elif mode == "shoot":
		if kneeling:
			want_clip = _pick_first(["crouch_aim", "fire", "idle_aim", "idle"])
		else:
			want_clip = _pick_first(["fire", "fire_alt", "idle_aim", "idle"])
	elif speed > 5.8 and mode == "run":
		want_clip = _pick_first(["sprint", "run", "walk", "idle"])
	elif mode == "run" or speed > 3.2:
		want_clip = _pick_first(["run", "sprint", "walk", "idle"])
	elif speed > 0.25 or mode == "walk" or mode == "carry":
		want_clip = _pick_first(["crouch_walk", "walk", "run", "idle"]) if kneeling else _pick_first(["walk", "run", "idle"])
	else:
		if kneeling:
			want_clip = _pick_first(["crouch_aim" if rifle_mode == "aim" else "crouch_idle", "crouch_idle", "idle"])
		else:
			want_clip = _pick_first(["idle_aim" if rifle_mode == "aim" else "idle", "idle"])

	if want_clip != "":
		_play_clip(want_clip, 0.14 if mode == "shoot" else 0.18)

	var bob: float = 0.0
	var pitch: float = 0.0
	var roll: float = 0.0
	match mode:
		"run":
			_phase += dt * (7.2 + speed * 1.25)
			bob = absf(sin(_phase + phase_offset)) * 0.03
			pitch = 0.04
		"walk", "carry":
			_phase += dt * (4.4 + speed * 1.45)
			bob = absf(sin(_phase + phase_offset)) * 0.015
		"shoot":
			pitch = -_recoil * 0.045
		"work":
			bob = sin(_idle_time * 2.3 + phase_offset) * 0.008
		_:
			bob = sin(_idle_time * 1.5 + phase_offset) * 0.004

	var squash: float = 1.0 - sin((1.0 - _transition) * PI) * 0.03 if _transition > 0.0 else 1.0
	# No +0.05 lift: at SCALE the boot soles sit on y=0 (see SCALE).
	_body.position.y = bob
	_body.scale = Vector3(1.0, squash, 1.0)
	_body.rotation = Vector3(pitch, PI, roll)
	_crate_holder.position.y = bob
	_crate_holder.rotation = Vector3(-pitch * 0.7, 0.0, -roll * 0.7)
	_muzzle.position.y = (0.98 if kneeling else 1.24) + bob
