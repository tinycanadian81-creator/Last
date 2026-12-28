extends Node3D
class_name SoldierVisual

## Animated soldier built from the baked poses inside the reference-base GLB.
##
## The source model has no skeleton: each pose is a separate static mesh
## (walk / guard / kneel / carry / inspect / repair / lean) with its own
## AK-74M node. This visual clones those shared meshes once, switches the
## visible pose, and adds procedural body motion (bob, sway, forward lean,
## breathing, work bend, recoil) so the figure reads as walking, running,
## kneeling or working at the game's camera distance. The rifle can stay
## slung on the back (base duties), be held at low-ready (moving infantry)
## or shouldered and aimed (kneeling / guarding infantry).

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

var current_pose: String = "walk"
var rifle_mode: String = "ready" # slung | ready | aim

var _body: Node3D
var _rifle_holder: Node3D
var _crate_holder: Node3D
var _muzzle: Node3D
var _pose_holders: Dictionary = {}
var _rifle_nodes: Dictionary = {}
var _slung_transforms: Dictionary = {}
var _phase: float = 0.0
var _idle_time: float = 0.0
var _recoil: float = 0.0
var _transition: float = 0.0

func _init() -> void:
	name = "SoldierVisual"
	_body = Node3D.new()
	_body.name = "Body"
	# Baked soldier meshes face +Z; the game convention is forward = -Z.
	_body.rotation.y = PI
	add_child(_body)

	_rifle_holder = Node3D.new()
	_rifle_holder.scale = Vector3.ONE * 0.6
	_rifle_holder.name = "RifleHolder"
	_rifle_holder.visible = false
	add_child(_rifle_holder)
	_crate_holder = Node3D.new()
	_crate_holder.name = "CrateHolder"
	add_child(_crate_holder)
	_muzzle = Node3D.new()
	_muzzle.name = "Muzzle"
	_muzzle.position = Vector3(0.17, 1.24, -0.94)
	add_child(_muzzle)

	for pose_name in POSES.keys():
		var spec: Array = POSES[pose_name]
		var soldier_name := String(spec[0])
		var rifle_name := String(spec[1])
		var y_offset := float(spec[2])

		var holder := Node3D.new()
		holder.name = "Pose_" + pose_name
		_body.add_child(holder)
		_pose_holders[pose_name] = holder

		var soldier := _make_fbx_soldier()
		if soldier != null:
			soldier.position = Vector3(0.0, y_offset, 0.0)
			holder.add_child(soldier)

		var rifle := MilitaryBaseModel.duplicate_reference_node(rifle_name)
		if rifle != null:
			var soldier_xf := MilitaryBaseModel.reference_node_transform(soldier_name)
			var rifle_xf := MilitaryBaseModel.reference_node_transform(rifle_name)
			# Convert the baked slung transform into game axes (forward -Z).
			var slung := Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, y_offset, 0.0)) * (soldier_xf.affine_inverse() * rifle_xf)
			_slung_transforms[pose_name] = slung
			_configure_meshes(rifle)
			_rifle_holder.add_child(rifle)
			_rifle_nodes[pose_name] = rifle

	# The carried crate belongs to the carry pose only.
	var crate := MilitaryBaseModel.duplicate_reference_node("MilitaryCrate_Carried")
	if crate != null:
		var carry_xf := MilitaryBaseModel.reference_node_transform("Soldier_Carry_Crate")
		var crate_xf := MilitaryBaseModel.reference_node_transform("MilitaryCrate_Carried")
		crate.transform = Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO) * (carry_xf.affine_inverse() * crate_xf)
		_configure_meshes(crate)
		_crate_holder.add_child(crate)

	set_pose("walk", true)
	_update_rifle_transform()

static var _fbx_scene: PackedScene = null
static var _variant_counter: int = 0
static var _soldier_mats: Dictionary = {}
func _make_fbx_soldier() -> Node3D:
	_variant_counter += 1
	var path := "res://models/soldier2/fsb.glb" if _variant_counter % 2 == 0 else "res://models/soldier2/fsb.glb"
	var scene: PackedScene = load(path)
	if scene == null:
		return null
	var inst := scene.instantiate() as Node3D
	inst.scale = Vector3.ONE * 1.0
	_configure_meshes(inst)
	# BoneAttachment3D for rifle on right hand bone if skeleton exists.
	var skels := inst.find_children("*", "Skeleton3D", true, false)
	if not skels.is_empty():
		var skel := skels[0] as Skeleton3D
		for i in skel.get_bone_count():
			var bn := skel.get_bone_name(i).to_lower()
			if "righthand" in bn or "hand_r" in bn or "hand.r" in bn:
				var att := BoneAttachment3D.new()
				att.bone_name = skel.get_bone_name(i)
				skel.add_child(att)
				break
	var rifle_node := inst.find_child("WZ96 Beryl", true, false) as Node3D
	if rifle_node != null:
		rifle_node.rotation_degrees.x = -90
	var gun := inst.find_child("Gun_99", true, false) as Node3D
	var skel5 := inst.find_child("Skeleton3D", true, false) as Skeleton3D
	if gun != null and skel5 != null:
		var att := BoneAttachment3D.new()
		for i5 in skel5.get_bone_count():
			if "RightHand" in skel5.get_bone_name(i5):
				att.bone_name = skel5.get_bone_name(i5)
				break
		skel5.add_child(att)
		gun.reparent(att)
	# UAL retarget attempt: attach library, play Idle_Loop if tracks resolve.
	var ap := inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap == null:
		ap = AnimationPlayer.new(); inst.add_child(ap)
	var lib_scene: PackedScene = load("res://models/animations/ual1_standard.glb")
	if lib_scene != null:
		var lib_inst := lib_scene.instantiate()
		var lib_ap := lib_inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if lib_ap != null:
			for lib_name in lib_ap.get_animation_library_list():
				if not ap.has_animation_library(lib_name):
					ap.add_animation_library(lib_name, lib_ap.get_animation_library(lib_name))
		lib_inst.queue_free()
	if ap.has_animation("Jog_Fwd_Loop"):
		ap.play("Jog_Fwd_Loop")
	elif ap.has_animation("Idle_Loop"):
		ap.play("Idle_Loop")
	return inst

func _apply_soldier_textures(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		var key := "body"
		if mi.name in ["Head", "Face", "Eye"]:
			key = "head"
		elif mi.name == "Bottom_Part":
			key = "lower"
		if not _soldier_mats.has(key):
			var m := StandardMaterial3D.new()
			m.albedo_texture = load("res://textures/soldier/" + key + ".jpg")
			m.roughness = 0.9
			_soldier_mats[key] = m
		mi.material_override = _soldier_mats[key]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		mi.visibility_range_end = 190.0
		mi.visibility_range_end_margin = 16.0
	for child in node.get_children():
		_apply_soldier_textures(child)

static var _camo_mat: StandardMaterial3D = null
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
		mi.visibility_range_end = 190.0
		mi.visibility_range_end_margin = 16.0
	for child in node.get_children():
		_configure_meshes(child, camo)

func set_pose(pose_name: String, instant: bool = false) -> void:
	if not POSES.has(pose_name):
		pose_name = "walk"
	if pose_name != current_pose and not instant:
		_transition = 1.0
	current_pose = pose_name
	for key in _pose_holders.keys():
		(_pose_holders[key] as Node3D).visible = String(key) == pose_name
	for key in _rifle_nodes.keys():
		(_rifle_nodes[key] as Node3D).visible = String(key) == pose_name
	_crate_holder.visible = pose_name == "carry"
	_update_rifle_transform()

func set_rifle_mode(mode: String) -> void:
	if mode in ["slung", "ready", "aim"]:
		rifle_mode = mode
		_update_rifle_transform()

func _update_rifle_transform() -> void:
	var rifle := _rifle_nodes.get(current_pose, null) as Node3D
	if rifle == null:
		return
	# Hands are busy carrying / repairing / inspecting: rifle stays slung.
	var effective := rifle_mode
	if current_pose in ["carry", "repair", "inspect", "lean"]:
		effective = "slung"
	if effective == "slung":
		var slung: Transform3D = _slung_transforms.get(current_pose, Transform3D.IDENTITY)
		# Baked sling sits a little proud of the backpack on bent poses.
		slung.origin.x *= 0.72
		slung.origin.y -= 0.04
		slung.origin.z -= 0.11
		rifle.transform = slung
		_muzzle.position = Vector3(0.0, 1.35, -0.25)
	elif effective == "aim":
		var kneeling := current_pose == "kneel"
		var y := 1.02 if kneeling else 1.30
		rifle.transform = Transform3D(
			Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.RIGHT, 0.02),
			Vector3(0.24, y - 0.08, -0.20))
		_muzzle.position = Vector3(0.24, y - 0.05, -0.78)
	else: # low-ready while moving
		var y := 1.04 if current_pose == "kneel" else 1.16
		rifle.transform = Transform3D(
			Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.RIGHT, -0.16),
			Vector3(0.24, y - 0.10, -0.18))
		_muzzle.position = Vector3(0.24, y - 0.02, -0.76)

func play_recoil() -> void:
	_recoil = 1.0

func get_muzzle_global() -> Vector3:
	return _muzzle.global_position

func has_rifle() -> bool:
	return _rifle_nodes.has(current_pose)

## Procedural locomotion / idle motion. mode: walk | run | kneel | guard |
## work | carry | idle. speed is the actual ground speed in m/s.
func animate(dt: float, speed: float, mode: String, phase_offset: float = 0.0) -> void:
	_idle_time += dt
	var ap2 := find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap2 != null:
		var clip := "Pistol_Aim_Neutral" if mode == "shoot" else ("Idle_Loop" if speed < 0.2 else "Jog_Fwd_Loop")
		if ap2.has_animation(clip) and ap2.current_animation != clip:
			ap2.play(clip)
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
			bob = absf(s) * 0.11
			pitch = 0.24 + sin((_phase + phase_offset) * 2.0) * 0.025
			roll = s * 0.09
			yaw_sway = s * 0.05
		"walk", "carry":
			_phase += dt * (4.0 + speed * 1.55)
			var s := sin(_phase + phase_offset)
			bob = absf(s) * (0.032 if mode == "walk" else 0.024)
			pitch = (0.045 if mode == "walk" else 0.075) + sin((_phase + phase_offset) * 2.0) * 0.012
			roll = s * 0.034
			yaw_sway = s * 0.032
		"kneel":
			bob = sin(_idle_time * 1.7 + phase_offset) * 0.006
			pitch = 0.055 + _recoil * 0.045
			yaw_sway = sin(_idle_time * 0.55 + phase_offset) * 0.018
		"work":
			bob = sin(_idle_time * 2.3 + phase_offset) * 0.012
			# Repair pose is already bent over; inspect pose is upright.
			pitch = (0.035 + sin(_idle_time * 2.3 + phase_offset) * 0.03) if current_pose == "repair" else (0.13 + sin(_idle_time * 2.3 + phase_offset) * 0.06)
			roll = sin(_idle_time * 1.15 + phase_offset) * 0.025
		"shoot":
			# Crouch while firing, recoil kick.
			bob = -0.16 + sin(_idle_time * 2.0 + phase_offset) * 0.008
			pitch = 0.14 + _recoil * 0.10
			yaw_sway = sin(_idle_time * 0.8 + phase_offset) * 0.02
		"guard":
			bob = sin(_idle_time * 1.5 + phase_offset) * 0.007
			pitch = 0.018
			yaw_sway = sin(_idle_time * 0.42 + phase_offset) * 0.12
		_:
			bob = sin(_idle_time * 1.5 + phase_offset) * 0.006
			yaw_sway = sin(_idle_time * 0.5 + phase_offset) * 0.03

	var squash := 1.0 - sin((1.0 - _transition) * PI) * 0.055 if _transition > 0.0 else 1.0
	_body.position.y = bob + 0.13
	_body.scale = Vector3(1.0, squash, 1.0)
	_body.rotation = Vector3(pitch, PI + yaw_sway, roll)
	_rifle_holder.position = Vector3(0.0, bob, _recoil * 0.045)
	# Body is yawed PI (model +Z -> game -Z), so pitch/roll signs flip for
	# the rifle/crate holders that live in game axes.
	_rifle_holder.rotation = Vector3(-pitch * 0.65, yaw_sway * 0.5, -roll * 0.65)
	_crate_holder.position.y = bob
	_crate_holder.rotation = Vector3(-pitch * 0.7, 0.0, -roll * 0.7)
	var skel3 := find_child("Skeleton3D", true, false) as Skeleton3D
	if skel3 != null and speed > 0.2:
		var ph2 := sin(_phase + phase_offset)
		for pair2 in [["Bone.007", ph2], ["Bone.010", -ph2]]:
			for i2 in skel3.get_bone_count():
				if pair2[0] in skel3.get_bone_name(i2):
					skel3.set_bone_pose_rotation(i2, Quaternion(Vector3.RIGHT, float(pair2[1]) * 0.15))
					break
	var skel4 := find_child("Skeleton3D", true, false) as Skeleton3D
	if skel4 != null:
		for pair3 in [["Bone.013", -0.6], ["Bone.036", -0.6]]:
			for i3 in skel4.get_bone_count():
				if pair3[0] in skel4.get_bone_name(i3):
					skel4.set_bone_pose_rotation(i3, Quaternion(Vector3.RIGHT, float(pair3[1])))
					break
	_muzzle.position.y = (1.05 if current_pose == "kneel" else 1.27) + bob
