extends Node3D
class_name SoldierVisual

## Single-rig soldier visual powered by fsb.glb + cached UAL AnimationLibrary.
## Avoids loading 8x copies of fsb.glb / ual1_standard.glb per soldier and
## attaches Gun_99 cleanly to a single RightHand BoneAttachment3D.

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
const JOG_CLIPS := ["Jog_Fwd_Loop", "Run_Fwd_Loop", "Walk_Loop", "Jog_Fwd"]
const IDLE_CLIPS := ["Idle_Loop", "Idle", "Idle_Neutral"]

static var _fsb_scene: PackedScene = null
static var _ual_libs: Dictionary = {}
static var _ual_loaded: bool = false
static var _camo_mat: StandardMaterial3D = null

var current_pose: String = "walk"
var rifle_mode: String = "ready" # slung | ready | aim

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
var _phase: float = 0.0
var _idle_time: float = 0.0
var _recoil: float = 0.0
var _transition: float = 0.0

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

	_gun_node = inst.find_child("Gun_99", true, false) as Node3D
	if _gun_node != null and _skel != null:
		var hand_bone := ""
		var hand_idx := -1
		for i in _skel.get_bone_count():
			var bn := _skel.get_bone_name(i)
			var bnl := bn.to_lower()
			if "righthand" in bnl or "hand_r" in bnl or "hand.r" in bnl:
				hand_bone = bn
				hand_idx = i
				break
		if hand_idx >= 0:
			var gun_in_inst := _transform_to_ancestor(_gun_node, inst)
			var hand_in_inst := _transform_to_ancestor(_skel, inst) * _skel.get_bone_global_rest(hand_idx)
			var att := BoneAttachment3D.new()
			att.name = "RightHandGunAttachment"
			att.bone_name = hand_bone
			_skel.add_child(att)
			var old_parent := _gun_node.get_parent()
			if old_parent != null:
				old_parent.remove_child(_gun_node)
			_gun_node.owner = null
			att.add_child(_gun_node)
			_gun_node.transform = hand_in_inst.affine_inverse() * gun_in_inst
			_gun_node.visible = true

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
	if _clip_idle != "":
		_ap.play(_clip_idle)
	elif _clip_jog != "":
		_ap.play(_clip_jog)
	return inst

static func _transform_to_ancestor(node: Node, ancestor: Node) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = node
	while cur != null and cur != ancestor:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf

func _pick_clip(candidates: Array) -> String:
	if _ap == null:
		return ""
	for c in candidates:
		if _ap.has_animation(c):
			return String(c)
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
		rifle_mode = mode

func play_recoil() -> void:
	_recoil = 1.0

func get_muzzle_global() -> Vector3:
	return _muzzle.global_position

func has_rifle() -> bool:
	return _gun_node != null

func animate(dt: float, speed: float, mode: String, phase_offset: float = 0.0) -> void:
	_idle_time += dt
	if _ap != null:
		var clip := _clip_aim if (mode == "shoot" and _clip_aim != "") else (_clip_idle if speed < 0.25 else _clip_jog)
		if clip != "" and _ap.current_animation != clip:
			_ap.play(clip)
	_recoil = maxf(0.0, _recoil - dt * 7.0)
	_transition = maxf(0.0, _transition - dt * 4.5)

	var bob := 0.0
	var pitch := 0.0
	var roll := 0.0
	var yaw_sway := 0.0
	match mode:
		"run":
			_phase += dt * (7.0 + speed * 1.25)
			var s := sin(_phase + phase_offset)
			bob = absf(s) * 0.08
			pitch = 0.14
			roll = s * 0.05
		"walk", "carry":
			_phase += dt * (4.0 + speed * 1.55)
			var s := sin(_phase + phase_offset)
			bob = absf(s) * 0.025
			pitch = 0.04
		"shoot":
			bob = -0.04
			pitch = 0.05 + _recoil * 0.07
		"work":
			bob = sin(_idle_time * 2.3 + phase_offset) * 0.01
			pitch = 0.06
		_:
			bob = sin(_idle_time * 1.5 + phase_offset) * 0.006

	var squash := 1.0 - sin((1.0 - _transition) * PI) * 0.04 if _transition > 0.0 else 1.0
	_body.position.y = bob + 0.13
	_body.scale = Vector3(1.0, squash, 1.0)
	_body.rotation = Vector3(pitch, PI + yaw_sway, roll)
	_crate_holder.position.y = bob
	_crate_holder.rotation = Vector3(-pitch * 0.7, 0.0, -roll * 0.7)
	_muzzle.position.y = (1.05 if current_pose == "kneel" else 1.24) + bob
