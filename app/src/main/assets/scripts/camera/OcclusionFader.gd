extends RefCounted
class_name OcclusionFader

# Softly cuts away upper storeys of tall voxel buildings blocking the camera sightline
# to the player vehicle, restoring them automatically once the line of sight clears.

var _faded_ids: Dictionary = {} # b_id -> true
var _check_timer: float = 0.0

func reset(voxel_sys: Node) -> void:
	if voxel_sys != null and voxel_sys.has_method("set_building_cutaway"):
		for bid in _faded_ids.keys():
			voxel_sys.set_building_cutaway(int(bid), false)
	_faded_ids.clear()
	_check_timer = 0.0

func tick(dt: float, cam_pos: Vector3, player_pos: Vector3, voxel_sys: Node) -> void:
	if voxel_sys == null or not voxel_sys.has_method("get_occluding_buildings"):
		return
	_check_timer -= dt
	if _check_timer > 0.0:
		return
	_check_timer = 0.10

	var blockers: Array = voxel_sys.get_occluding_buildings(cam_pos, player_pos)
	var next_set: Dictionary = {}
	for raw_id in blockers:
		var bid := int(raw_id)
		next_set[bid] = true
		if not _faded_ids.has(bid):
			voxel_sys.set_building_cutaway(bid, true)

	for old_id in _faded_ids.keys():
		if not next_set.has(old_id):
			voxel_sys.set_building_cutaway(int(old_id), false)
	_faded_ids = next_set
