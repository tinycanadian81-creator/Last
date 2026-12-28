extends Node3D
class_name SoldierVisual

## Single-rig soldier visual powered by fsb.glb + cached UAL AnimationLibrary.
## Keeps Gun_99 correctly scaled on RightHand BoneAttachment3D and drives
## real Mixamo skeleton poses (stride, aim raise, bolt rack, recoil, reload)
## whenever UAL track bone paths do not match Sketchfab's numeric suffixes.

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
const UAL_PATH := "res://models/animations/ual1_standard.glb"
const AIM_CLIPS := ["Rifle_Aim_Loop", "Rifle_Aim_Idle", "Rifle_Shoot", "Rifle_Idle_Loop", "Shoot", "Pistol_Aim_Neutral"]
const JOG_CLIPS := ["Jog_Fwd_Loop", "Run_Fwd_Loop", "Walk_Loop", "Jog_Fwd", "Walk_Fwd_Loop"]
const IDLE_CLIPS := ["Idle_Loop", "Idle", "Idle_Neutral"]
const RELOAD_CLIPS := ["Reload", "Rifle_Reload", "Reload_Loop"]
const MAG_CAPACITY := 18

static var _fsb_scene: PackedScene = null
static var _ual_libs: Dictionary = {}
static var _ual_loaded: bool = false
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
var _clip_aim: String = ""
var _clip_jog: String = ""
var _clip_idle: String = ""
var _clip_reload: String = ""
var _ual_tracks_match: bool = false
var _bones: Dictionary = {}
var _arm_rest_dir := Vector3(-1.0, 0.0, 0.0)
var _arm_pose_kind: String = "tpose"

var _phase: float = 0.0
var _idle_time: float = 0.0
var _recoil: float = 0.0
var _transition: float = 0.0
var _aim_blend: float = 0.0
var _walk_blend: float = 0.0
var _rack_timer: float = 0.0
var _reload_timer: float = 0.0
var _shots_in_mag: int = 0
var _last_mode: String = "idle"

func _init() -> void:
	name = "SoldierVisual"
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

static func _ensure_ual_libs() -> void:
	if _ual_loaded:
		return
	_ual_loaded = true
	var lib_scene := load(UAL_PATH) as PackedScene
	if lib_scene == null:
		return
	var lib_inst := lib_scene.instantiate()
	var lib_ap := lib_inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if lib_ap != null:
		for lib_name in lib_ap.get_animation_library_list():
			_ual_libs[lib_name] = lib_ap.get_animation_library(lib_name)
	lib_inst.queue_free()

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
		_resolve_bones()
		_detect_arm_rest_pose()

	_gun_node = inst.find_child("Gun_99", true, false) as Node3D
	if _gun_node != null and _skel != null:
		var hand_bone: String = ""
		var hand_idx: int = _bone("righthand")
		if hand_idx >= 0:
			hand_bone = _skel.get_bone_name(hand_idx)
		if hand_bone != "":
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
	_ensure_ual_libs()
	for lib_name in _ual_libs.keys():
		if not _ap.has_animation_library(lib_name):
			_ap.add_animation_library(lib_name, _ual_libs[lib_name])

	_clip_aim = _pick_clip(AIM_CLIPS)
	_clip_jog = _pick_clip(JOG_CLIPS)
	_clip_idle = _pick_clip(IDLE_CLIPS)
	_clip_reload = _pick_clip(RELOAD_CLIPS)
	_ual_tracks_match = _check_ual_track_match()

	if not _diag_logged:
		_diag_logged = true
		var sample_path: String = ""
		var all_clips: PackedStringArray = _ap.get_animation_list()
		if all_clips.size() > 0:
			var a0: Animation = _ap.get_animation(all_clips[0])
			if a0 != null and a0.get_track_count() > 0:
				sample_path = String(a0.track_get_path(0))
		print("[SoldierVisual] clips=", all_clips.size(), " matched=", _ual_tracks_match, " sample=", sample_path, " arm_rest=", _arm_rest_dir, " pose=", _arm_pose_kind, " bones=", _bones.size())

	if _ual_tracks_match:
		if _clip_idle != "":
			_ap.play(_clip_idle)
		elif _clip_jog != "":
			_ap.play(_clip_jog)
	else:
		_ap.stop()
	return inst

func _resolve_bones() -> void:
	_bones.clear()
	if _skel == null:
		return
	for i in _skel.get_bone_count():
		var bnl: String = _skel.get_bone_name(i).to_lower()
		if "top_end" in bnl or "thumb" in bnl or "index" in bnl or "middle" in bnl or "ring" in bnl or "pinky" in bnl:
			continue
		if "hips" in bnl and not _bones.has("hips"):
			_bones["hips"] = i
		elif "spine2" in bnl and not _bones.has("spine2"):
			_bones["spine2"] = i
		elif "spine1" in bnl and not _bones.has("spine1"):
			_bones["spine1"] = i
		elif "spine" in bnl and not ("1" in bnl or "2" in bnl) and not _bones.has("spine"):
			_bones["spine"] = i
		elif "neck" in bnl and not _bones.has("neck"):
			_bones["neck"] = i
		elif "head" in bnl and not _bones.has("head"):
			_bones["head"] = i
		elif "leftshoulder" in bnl:
			_bones["leftshoulder"] = i
		elif "leftforearm" in bnl:
			_bones["leftforearm"] = i
		elif "leftarm" in bnl:
			_bones["leftarm"] = i
		elif "lefthand" in bnl:
			_bones["lefthand"] = i
		elif "rightshoulder" in bnl:
			_bones["rightshoulder"] = i
		elif "rightforearm" in bnl:
			_bones["rightforearm"] = i
		elif "rightarm" in bnl:
			_bones["rightarm"] = i
		elif "righthand" in bnl:
			_bones["righthand"] = i
		elif "leftupleg" in bnl:
			_bones["leftupleg"] = i
		elif "leftleg" in bnl:
			_bones["leftleg"] = i
		elif "leftfoot" in bnl:
			_bones["leftfoot"] = i
		elif "rightupleg" in bnl:
			_bones["rightupleg"] = i
		elif "rightleg" in bnl:
			_bones["rightleg"] = i
		elif "rightfoot" in bnl:
			_bones["rightfoot"] = i

func _bone(key: String) -> int:
	return int(_bones.get(key, -1))

func _detect_arm_rest_pose() -> void:
	var r_arm: int = _bone("rightarm")
	var r_fore: int = _bone("rightforearm")
	if _skel != null and r_arm >= 0 and r_fore >= 0:
		var d: Vector3 = _skel.get_bone_global_rest(r_fore).origin - _skel.get_bone_global_rest(r_arm).origin
		if d.length_squared() > 0.0001:
			_arm_rest_dir = d.normalized()
	if _arm_rest_dir.z > 0.45:
		_arm_pose_kind = "raised"
	elif _arm_rest_dir.y < -0.35:
		_arm_pose_kind = "apose"
	else:
		_arm_pose_kind = "tpose"

func _check_ual_track_match() -> bool:
	if _ap == null or _skel == null:
		return false
	var test_clip: String = _clip_jog if _clip_jog != "" else _clip_idle
	if test_clip == "":
		return false
	var anim: Animation = _ap.get_animation(test_clip)
	if anim == null:
		return false
	var matched: int = 0
	for ti in anim.get_track_count():
		var tp: String = String(anim.track_get_path(ti))
		var colon: int = tp.find(":")
		if colon < 0:
			continue
		var bone_name: String = tp.substr(colon + 1)
		if _skel.find_bone(bone_name) >= 0:
			matched += 1
			if matched >= 4:
				return true
	return false

func _pick_clip(candidates: Array) -> String:
	if _ap == null:
		return ""
	for c in candidates:
		var cs: String = String(c)
		if _ap.has_animation(cs):
			return cs
	var low_list: PackedStringArray = _ap.get_animation_list()
	for c in candidates:
		var want: String = String(c).to_lower()
		for full_name in low_list:
			if want in String(full_name).to_lower():
				return String(full_name)
	return ""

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
		if mode == "aim" and rifle_mode != "aim":
			_rack_timer = maxf(_rack_timer, 0.55)
		rifle_mode = mode

func trigger_reload() -> void:
	if _reload_timer <= 0.0:
		_reload_timer = 1.65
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

func _set_bone_model_rot(b_key: String, ax1: Vector3, ang1: float, ax2: Vector3 = Vector3.ZERO, ang2: float = 0.0, ax3: Vector3 = Vector3.ZERO, ang3: float = 0.0) -> void:
	var idx: int = _bone(b_key)
	if idx < 0 or _skel == null:
		return
	var rest_q: Quaternion = _skel.get_bone_rest(idx).basis.orthonormalized().get_rotation_quaternion()
	var g_inv: Basis = _skel.get_bone_global_rest(idx).basis.orthonormalized().inverse()
	var dq := Quaternion.IDENTITY
	if absf(ang1) > 0.0001 and ax1.length_squared() > 0.0001:
		dq = Quaternion((g_inv * ax1).normalized(), ang1) * dq
	if absf(ang2) > 0.0001 and ax2.length_squared() > 0.0001:
		dq = Quaternion((g_inv * ax2).normalized(), ang2) * dq
	if absf(ang3) > 0.0001 and ax3.length_squared() > 0.0001:
		dq = Quaternion((g_inv * ax3).normalized(), ang3) * dq
	_skel.set_bone_pose_rotation(idx, (rest_q * dq).normalized())

func _update_procedural_skeleton(dt: float, speed: float, mode: String, phase_offset: float) -> void:
	if _skel == null:
		return

	var want_aim: float = 1.0 if (mode == "shoot" or rifle_mode == "aim") else 0.0
	var want_walk: float = clampf(speed / 2.2, 0.0, 1.0) if (mode == "run" or mode == "walk" or mode == "carry" or speed > 0.25) else 0.0
	var is_run: bool = (mode == "run" or speed > 4.2)

	if mode == "shoot" and _last_mode != "shoot" and _reload_timer <= 0.0:
		_rack_timer = maxf(_rack_timer, 0.55)
	if mode == "reload" and _reload_timer <= 0.0:
		trigger_reload()
	_last_mode = mode

	_aim_blend = move_toward(_aim_blend, want_aim, dt * 6.0)
	_walk_blend = move_toward(_walk_blend, want_walk, dt * 7.0)
	if _rack_timer > 0.0:
		_rack_timer = maxf(0.0, _rack_timer - dt)
	if _reload_timer > 0.0:
		var prev_r: float = _reload_timer
		_reload_timer = maxf(0.0, _reload_timer - dt)
		if prev_r > 0.40 and _reload_timer <= 0.40:
			_rack_timer = 0.42

	var rack_k: float = sin(clampf(_rack_timer / 0.55, 0.0, 1.0) * PI) if _rack_timer > 0.0 else 0.0

	var rel_drop: float = 0.0
	var rel_in: float = 0.0
	var gun_dip: float = 0.0
	if _reload_timer > 0.0:
		var rp: float = 1.0 - (_reload_timer / 1.65)
		if rp < 0.35:
			var k: float = rp / 0.35
			rel_drop = sin(k * PI * 0.5)
			gun_dip = rel_drop * 0.28
		elif rp < 0.72:
			var k2: float = (rp - 0.35) / 0.37
			rel_drop = 1.0 - k2
			rel_in = sin(k2 * PI)
			gun_dip = (1.0 - k2 * 0.5) * 0.28
		else:
			gun_dip = (1.0 - (rp - 0.72) / 0.28) * 0.14

	var s: float = sin(_phase + phase_offset)
	var c: float = cos(_phase + phase_offset)
	var stride_amp: float = (0.72 if is_run else 0.46) * _walk_blend
	var knee_amp: float = (0.88 if is_run else 0.55) * _walk_blend
	var breath: float = sin(_idle_time * 2.0 + phase_offset) * 0.025
	var kneel_k: float = 1.0 if current_pose == "kneel" else 0.0

	var l_hip_ang: float = -s * stride_amp - kneel_k * 0.85
	var r_hip_ang: float = s * stride_amp - kneel_k * 0.35
	var l_knee_ang: float = maxf(0.0, c) * knee_amp + maxf(0.0, s) * 0.18 * _walk_blend + kneel_k * 1.15
	var r_knee_ang: float = maxf(0.0, -c) * knee_amp + maxf(0.0, -s) * 0.18 * _walk_blend + kneel_k * 1.30
	var l_foot_ang: float = -l_knee_ang * 0.25 + s * 0.16 * _walk_blend
	var r_foot_ang: float = -r_knee_ang * 0.25 - s * 0.16 * _walk_blend

	_set_bone_model_rot("leftupleg", Vector3.RIGHT, l_hip_ang)
	_set_bone_model_rot("leftleg", Vector3.RIGHT, l_knee_ang)
	_set_bone_model_rot("leftfoot", Vector3.RIGHT, l_foot_ang)
	_set_bone_model_rot("rightupleg", Vector3.RIGHT, r_hip_ang)
	_set_bone_model_rot("rightleg", Vector3.RIGHT, r_knee_ang)
	_set_bone_model_rot("rightfoot", Vector3.RIGHT, r_foot_ang)

	var hip_twist: float = -s * 0.10 * _walk_blend
	var spine_lean: float = (0.06 * _walk_blend + 0.14 * _aim_blend - _recoil * 0.11) + breath
	var spine_twist: float = s * 0.11 * _walk_blend - 0.16 * _aim_blend
	var head_pitch: float = -0.06 * _aim_blend - _recoil * 0.06 + breath * 0.4
	var head_yaw: float = 0.14 * _aim_blend

	_set_bone_model_rot("hips", Vector3.UP, hip_twist)
	_set_bone_model_rot("spine", Vector3.RIGHT, spine_lean * 0.55, Vector3.UP, spine_twist * 0.55)
	_set_bone_model_rot("spine1", Vector3.RIGHT, spine_lean * 0.45, Vector3.UP, spine_twist * 0.45)
	_set_bone_model_rot("spine2", Vector3.RIGHT, breath * 0.5 + gun_dip * 0.18)
	_set_bone_model_rot("neck", Vector3.RIGHT, head_pitch * 0.4, Vector3.UP, head_yaw * 0.4)
	_set_bone_model_rot("head", Vector3.RIGHT, head_pitch * 0.6, Vector3.UP, head_yaw * 0.6, Vector3.BACK, -0.07 * _aim_blend)

	var kick: float = _recoil * 0.18
	var carry_bob: float = s * 0.05 * _walk_blend
	if _arm_pose_kind == "raised":
		var drop_ready: float = (1.0 - _aim_blend) * 0.24
		_set_bone_model_rot("rightarm", Vector3.RIGHT, drop_ready + gun_dip - kick + carry_bob)
		_set_bone_model_rot("rightforearm", Vector3.RIGHT, -_aim_blend * 0.14 + kick * 0.6)
		_set_bone_model_rot("leftarm", Vector3.RIGHT, drop_ready + rel_drop * 0.65 - rack_k * 0.22 + carry_bob, Vector3.BACK, rel_drop * 0.22)
		_set_bone_model_rot("leftforearm", Vector3.RIGHT, -0.18 * _aim_blend + rel_drop * 0.42 - rel_in * 0.30 - rack_k * 0.52)
	else:
		var z_drop_r: float = 1.28 if _arm_pose_kind == "tpose" else 0.48
		var z_drop_l: float = -1.28 if _arm_pose_kind == "tpose" else -0.48
		var r_pitch: float = lerpf(-0.62, -1.32, _aim_blend) + gun_dip - kick + carry_bob
		var r_elbow: float = lerpf(-0.68, -0.42, _aim_blend) + kick * 0.65
		var l_pitch: float = lerpf(-0.72, -1.26, _aim_blend) + rel_drop * 0.62 - rack_k * 0.18 + carry_bob
		var l_inward: float = lerpf(-0.36, -0.52, _aim_blend) + rel_drop * 0.24 - rack_k * 0.16
		var l_elbow: float = lerpf(-0.78, -0.58, _aim_blend) + rel_drop * 0.45 - rel_in * 0.32 - rack_k * 0.55

		_set_bone_model_rot("rightarm", Vector3.BACK, z_drop_r, Vector3.RIGHT, r_pitch, Vector3.UP, 0.12 * _aim_blend)
		_set_bone_model_rot("rightforearm", Vector3.RIGHT, r_elbow, Vector3.UP, 0.20)
		_set_bone_model_rot("leftarm", Vector3.BACK, z_drop_l + l_inward, Vector3.RIGHT, l_pitch)
		_set_bone_model_rot("leftforearm", Vector3.RIGHT, l_elbow, Vector3.UP, -0.26 - rack_k * 0.20)

func animate(dt: float, speed: float, mode: String, phase_offset: float = 0.0) -> void:
	_idle_time += dt
	if _ap != null and _ual_tracks_match:
		var clip: String = ""
		if mode == "reload" and _clip_reload != "":
			clip = _clip_reload
		elif mode == "shoot" and _clip_aim != "":
			clip = _clip_aim
		elif speed < 0.25:
			clip = _clip_idle
		else:
			clip = _clip_jog
		if clip != "" and _ap.current_animation != clip:
			_ap.play(clip)

	_recoil = maxf(0.0, _recoil - dt * 7.5)
	_transition = maxf(0.0, _transition - dt * 4.5)

	var bob: float = 0.0
	var pitch: float = 0.0
	var roll: float = 0.0
	match mode:
		"run":
			_phase += dt * (7.2 + speed * 1.25)
			var s := sin(_phase + phase_offset)
			bob = absf(s) * 0.06
			pitch = 0.08
			roll = s * 0.03
		"walk", "carry":
			_phase += dt * (4.4 + speed * 1.45)
			var s := sin(_phase + phase_offset)
			bob = absf(s) * 0.025
			pitch = 0.03
		"shoot":
			bob = -0.02
			pitch = 0.03 + _recoil * 0.04
		"work":
			bob = sin(_idle_time * 2.3 + phase_offset) * 0.01
			pitch = 0.06
		_:
			bob = sin(_idle_time * 1.5 + phase_offset) * 0.006

	if not _ual_tracks_match:
		_update_procedural_skeleton(dt, speed, mode, phase_offset)

	var squash: float = 1.0 - sin((1.0 - _transition) * PI) * 0.04 if _transition > 0.0 else 1.0
	_body.position.y = bob + 0.13
	_body.scale = Vector3(1.0, squash, 1.0)
	_body.rotation = Vector3(pitch, PI, roll)
	_crate_holder.position.y = bob
	_crate_holder.rotation = Vector3(-pitch * 0.7, 0.0, -roll * 0.7)
	_muzzle.position.y = (1.05 if current_pose == "kneel" else 1.24) + bob
