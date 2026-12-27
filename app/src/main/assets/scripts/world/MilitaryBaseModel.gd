extends RefCounted
class_name MilitaryBaseModel

## Reference military-base GLB (Meta AI / procedural-reference-base v17.0),
## adapted to the existing Last Tank world contract.
##
## Model-local layout (glTF metres, before the wrapper transform):
##   - perimeter wall is 112.3 x 78.3 m, ground apron is 156 x 112 m;
##   - the checkpoint / barrier gate is in the local +Z wall, around x=-27.
## Wrapper transform rotates that gate to the east (+X world) so it lines up
## with the existing highway at z=0, and scales the whole base to 0.85 so the
## perimeter lands on the old base footprint instead of swallowing the map:
##   world = CENTER + SCALE * Vector3(local.z, local.y, -local.x)
## Resulting perimeter: x -1442.5..-1375.9, z -70.7..24.7, gate corridor
## z -4.4..5.6 at x=-1375.9. Player spawn (-1406.0, 0, 1), the boom trigger
## (x > -1386.0) and the objective marker (-1380.0, 0, 0) stay valid unchanged.
##
## Rollback: set MilitaryBaseBuilder.USE_REFERENCE_BASE_MODEL = false.
## The old procedural base is still built by MilitaryBaseBuilder in that case.

const MODEL_PATH := "res://models/military_base/russian_base_reference_v17_0.glb"
const CENTER := Vector3(-1409.2, 0.0, -23.0)
const MODEL_SCALE := 0.85
const ROTATION_Y_DEG := 90.0

const SPAWN_POS := Vector3(-1406.0, 0.0, 1.0)
const GATE_POS := Vector3(-1375.9, 0.0, 0.0)
const REPAIR_PAD_POS := Vector3(-1393.9, 0.0, -24.7)
const HELIPAD_POS := Vector3(-1430.45, 0.0, 6.75)
const PARKED_HELI_POS := HELIPAD_POS
const PARKED_HELI_YAW := -0.199

# Nodes hidden in-game:
# - ContactShadows: transparent baked blobs; the game has real directional
#   shadows and blob shadows, and the transparent sheet z-fights the apron.
# - Barrier_Arm: replaced by the animated boom pivot (MissionController
#   rotates it open); the static arm would block the gate forever.
# - TigrM_Gate / Soldier_Checkpoint_Stop (+AK): they stand in the middle of
#   the gate driving corridor (world z ~= 0).
# - Mi24 + rotors: cloned by Mi24Helicopter so the detailed model itself is
#   the flyable support helicopter instead of a second procedural one.
# - Soldier_* / AK74M_* / carried crate: cloned by SoldierVisual and driven
#   by BaseSoldierLife / InfantrySquad, so the baked static figures do not
#   double the animated ones.
const HIDDEN_NODES: Array[String] = [
	"ContactShadows",
	"Barrier_Arm",
	"TigrM_Gate",
	"TigrM_Gate_Turret",
	"TigrM_HQ",
	"TigrM_HQ_Turret",
	"Mi24",
	"Mi24_Rotor",
	"Mi24_TailRotor",
	"Soldier_Checkpoint_Stop",
	"Soldier_Checkpoint_Guard",
	"Soldier_GuardBooth",
	"Soldier_Ural_Repair",
	"Soldier_Ural_Kneel",
	"Soldier_BMP_Top",
	"Soldier_BMP_Inspect",
	"Soldier_Carry_Crate",
	"Soldier_Walk_Parade",
	"Soldier_HQ_Guard",
	"Soldier_Mi24_Mechanic",
	"Soldier_Fuel_Guard",
	"Soldier_Hangar_Walk",
	"Soldier_Barracks_Lean",
	"AK74M_Checkpoint_Stop",
	"AK74M_Checkpoint_Guard",
	"AK74M_GuardBooth",
	"AK74M_Ural_Repair",
	"AK74M_Ural_Kneel",
	"AK74M_BMP_Top",
	"AK74M_BMP_Inspect",
	"AK74M_Carry_Crate",
	"AK74M_Walk_Parade",
	"AK74M_HQ_Guard",
	"AK74M_Mi24_Mechanic",
	"AK74M_Fuel_Guard",
	"AK74M_Hangar_Walk",
	"AK74M_Barracks_Lean",
	"MilitaryCrate_Carried",
]

# Simple axis-aligned collision boxes in model-local coordinates:
# [local_center_x, local_center_z, local_size_x, local_size_z, height_m]
# Height feeds projectile-vs-wall tests (shells may arc over the fence).
# Registered into WorldPhysicsManager (SpatialHashGrid), same as the old
# procedural base. No trimesh collisions: the player/zombie resolution is
# circle-vs-AABB in XZ, so a few dozen boxes are the correct granularity.
const COLLISION_BOXES: Array = [
	# Buildings
	[-46.0, -1.0, 12.0, 24.2, 7.0], # Barracks
	[-47.0, 19.0, 11.7, 13.7, 7.0], # HQ
	[-38.0, 33.0, 8.7, 7.7, 4.5], # Checkpoint
	[-20.5, 36.5, 3.2, 3.2, 3.2], # GuardBooth
	[44.0, -24.0, 14.6, 18.2, 8.5], # Hangar_1
	[44.0, -4.0, 14.6, 18.2, 8.5], # Hangar_2
	[46.0, 17.0, 13.9, 13.8, 7.0], # Warehouse
	[2.0, -33.0, 25.5, 5.5, 4.0], # FuelTanks
	[34.0, 29.0, 17.0, 10.0, 2.0], # Training (shrunk: low obstacles only)
	# Watchtowers (shrunk to the leg footprint)
	[-53.0, -36.0, 4.4, 4.4],
	[53.0, -36.0, 4.4, 4.4],
	[53.0, 36.0, 4.4, 4.4],
	[-53.0, 36.0, 4.4, 4.4],
	[-16.0, 35.0, 4.4, 4.4], # Tower_Gate
	# Parked vehicles / helicopter
	[29.0, -27.0, 7.6, 3.6], # BMP2_1
	[29.0, -19.0, 7.6, 3.6], # BMP2_2
	[29.0, -11.0, 7.6, 3.6], # BMP2_3
	[29.0, 7.0, 7.6, 3.6], # BMP2_4
	[10.0, 24.0, 7.6, 3.6], # BMP2_Player (parked)
	[-32.0, 17.0, 5.9, 2.9], # TigrM_HQ
	[29.0, -2.0, 8.2, 3.0], # Truck_1 (Ural)
	[2.0, -24.0, 8.2, 3.0], # Truck_2 (Ural)
	# No Mi24 box: the detailed helicopter is dynamic and leaves this spot.
]


static var _template_root: Node3D

static func _get_template_root() -> Node3D:
	if _template_root != null and is_instance_valid(_template_root):
		return _template_root
	var packed := load(MODEL_PATH) as PackedScene
	if packed == null:
		push_error("MilitaryBaseModel: failed to load template %s" % MODEL_PATH)
		return null
	_template_root = packed.instantiate() as Node3D
	return _template_root

## Duplicate one baked node (soldier pose, AK, Mi-24 part) from the reference
## GLB. Meshes/materials stay shared with the base model, so clones are cheap;
## the caller owns the returned node and must add it to the tree.
static func duplicate_reference_node(node_name: String) -> Node3D:
	var template := _get_template_root()
	if template == null:
		return null
	var source := template.find_child(node_name, true, false) as Node3D
	if source == null:
		push_error("MilitaryBaseModel: reference node not found: %s" % node_name)
		return null
	var copy := source.duplicate() as Node3D
	copy.visible = true
	return copy

static func reference_node_transform(node_name: String) -> Transform3D:
	var template := _get_template_root()
	if template == null:
		return Transform3D.IDENTITY
	var source := template.find_child(node_name, true, false) as Node3D
	return source.transform if source != null else Transform3D.IDENTITY

static func local_to_world(local_x: float, local_z: float) -> Vector2:
	return Vector2(CENTER.x + MODEL_SCALE * local_z, CENTER.z - MODEL_SCALE * local_x)

static func build(parent: Node3D, physics: Node) -> Dictionary:
	var packed := load(MODEL_PATH) as PackedScene
	if packed == null:
		push_error("MilitaryBaseModel: failed to load %s" % MODEL_PATH)
		return {}
	var root := packed.instantiate() as Node3D
	if root == null:
		push_error("MilitaryBaseModel: %s did not instantiate as Node3D" % MODEL_PATH)
		return {}
	root.name = "MilitaryBaseModel"
	root.position = CENTER
	root.rotation_degrees.y = ROTATION_Y_DEG
	root.scale = Vector3(MODEL_SCALE, MODEL_SCALE, MODEL_SCALE)
	parent.add_child(root)

	var stats := {"mesh_instances": 0, "surfaces": 0, "hidden": 0, "lights_disabled": 0}
	_adapt_node(root, stats)

	var collision_count := 0
	if physics != null and physics.has_method("register_box"):
		collision_count = _register_collisions(physics)

	print("[BASE] Reference base model loaded: meshes=%d surfaces=%d hidden=%d collisions=%d" % [
		int(stats["mesh_instances"]), int(stats["surfaces"]), int(stats["hidden"]), collision_count])
	return {
		"root": root,
		"spawn_pos": SPAWN_POS,
		"gate_pos": GATE_POS,
		"repair_pad_pos": REPAIR_PAD_POS,
		"helipad_pos": HELIPAD_POS,
		"mesh_instances": int(stats["mesh_instances"]),
		"surfaces": int(stats["surfaces"]),
		"collision_count": collision_count,
	}

static func _register_collisions(physics: Node) -> int:
	var count := 0
	for spec in COLLISION_BOXES:
		var c := local_to_world(float(spec[0]), float(spec[1]))
		# Local X size becomes world Z extent and vice versa (90 degree yaw).
		var hw := MODEL_SCALE * float(spec[3]) * 0.5
		var hd := MODEL_SCALE * float(spec[2]) * 0.5
		var box_height := float(spec[4]) * MODEL_SCALE if spec.size() > 4 else 4.5
		physics.register_box(c.x, c.y, hw, hd, box_height)
		count += 1

	# Perimeter fence (world AABBs), east side split around the gate corridor.
	var west_x := CENTER.x - MODEL_SCALE * 39.17
	var east_x := CENTER.x + MODEL_SCALE * 39.17
	var north_z := CENTER.z - MODEL_SCALE * 56.17
	var south_z := CENTER.z + MODEL_SCALE * 56.17
	var mid_x := (west_x + east_x) * 0.5
	var mid_z := (north_z + south_z) * 0.5
	var half_w := (east_x - west_x) * 0.5
	var half_d := (south_z - north_z) * 0.5
	physics.register_box(west_x, mid_z, 0.45, half_d, 3.0)
	physics.register_box(mid_x, north_z, half_w, 0.45, 3.0)
	physics.register_box(mid_x, south_z, half_w, 0.45, 3.0)
	count += 3
	# East fence: gate corridor z in [-4.4, 5.6] stays open.
	var gate_lo := -4.4
	var gate_hi := 5.6
	physics.register_box(east_x, (north_z + gate_lo) * 0.5, 0.45, (gate_lo - north_z) * 0.5, 3.0)
	physics.register_box(east_x, (gate_hi + south_z) * 0.5, 0.45, (south_z - gate_hi) * 0.5, 3.0)
	count += 2
	return count

static func _adapt_node(node: Node, stats: Dictionary) -> void:
	if node is Light3D:
		# The GLB carries a KHR_lights_punctual "OvercastSun". The game owns
		# its sun/fill lights and weather; a second directional light would
		# double the shadow pass on Android.
		(node as Light3D).visible = false
		stats["lights_disabled"] = int(stats["lights_disabled"]) + 1
	if HIDDEN_NODES.has(node.name) and node is Node3D:
		(node as Node3D).visible = false
		stats["hidden"] = int(stats["hidden"]) + 1
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		stats["mesh_instances"] = int(stats["mesh_instances"]) + 1
		if mi.mesh != null:
			stats["surfaces"] = int(stats["surfaces"]) + mi.mesh.get_surface_count()
		_apply_render_budget(mi)
	for child in node.get_children():
		_adapt_node(child, stats)

static func _apply_render_budget(mi: MeshInstance3D) -> void:
	var n := mi.name
	# Detail props: ~43k of the model's ~246k instanced triangles are crates,
	# soldiers and rifles. They only matter near the base, and small casters
	# are the worst value in the shadow pass.
	if n.begins_with("MilitaryCrate") or n.begins_with("Soldier_") or n.begins_with("AK74M"):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 130.0
		mi.visibility_range_end_margin = 12.0
		return
	if n.begins_with("BMP2") or n.begins_with("TigrM") or n.begins_with("Truck_") or n.begins_with("Mi24"):
		mi.visibility_range_end = 240.0
		mi.visibility_range_end_margin = 20.0
		return
	if n == "PolesTrees" or n == "Windows_Textured":
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 200.0
		mi.visibility_range_end_margin = 20.0
		mi.extra_cull_margin = 8.0
		return
	if n == "Ground" or n == "PerimeterWall":
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 8.0
		return
	# Buildings/towers keep shadows; they are the base's main silhouettes.
