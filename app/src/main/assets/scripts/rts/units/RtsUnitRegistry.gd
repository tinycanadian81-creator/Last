extends Node
class_name RtsUnitRegistry

# Central registry for RTS units backed by the existing SpatialHashGrid.
# Decouples selection, commands, serialization, and EventBus notifications from scene trees.

const GridCls := preload("res://scripts/core/SpatialHashGrid.gd")
const Cfg := preload("res://scripts/core/GameConfig.gd")
const DataCls := preload("res://scripts/rts/units/RtsUnitData.gd")

var grid: SpatialHashGrid = GridCls.new(Cfg.PHYSICS_CELL_SIZE)

var _next_id: int = 1
var _units_data: Dictionary = {} # int unit_id -> RtsUnitData
var _units_node: Dictionary = {} # int unit_id -> Node3D
var _tmp_ids: Array[int] = []

func clear() -> void:
	_units_data.clear()
	_units_node.clear()
	grid.clear()
	_next_id = 1

func register_unit(data: RtsUnitData, node: Node3D = null) -> int:
	if data == null:
		return -1
	var uid := data.unit_id
	if uid <= 0:
		uid = _next_id
		_next_id += 1
		data.unit_id = uid
	else:
		_next_id = maxi(_next_id, uid + 1)

	if node != null and is_instance_valid(node):
		data.position = node.position
		data.yaw = node.rotation.y
		_units_node[uid] = node
	else:
		_units_node.erase(uid)

	_units_data[uid] = data
	if data.alive:
		grid.insert_circle(uid, data.position.x, data.position.z, data.radius)

	var bus := get_node_or_null("/root/EventBus")
	if bus != null and bus.has_signal("rts_unit_registered"):
		bus.emit_signal("rts_unit_registered", uid, data.unit_class, data.faction)
	return uid

func unregister_unit(unit_id: int) -> void:
	if not _units_data.has(unit_id):
		return
	_units_data.erase(unit_id)
	_units_node.erase(unit_id)
	grid.remove(unit_id)
	var bus := get_node_or_null("/root/EventBus")
	if bus != null and bus.has_signal("rts_unit_unregistered"):
		bus.emit_signal("rts_unit_unregistered", unit_id)

func get_unit_data(unit_id: int) -> RtsUnitData:
	if _units_data.has(unit_id):
		return _units_data[unit_id] as RtsUnitData
	return null

func get_unit_node(unit_id: int) -> Node3D:
	if _units_node.has(unit_id):
		var n: Node3D = _units_node[unit_id] as Node3D
		if n != null and is_instance_valid(n):
			return n
	return null

func get_all_ids(faction_filter: String = "") -> Array[int]:
	var out: Array[int] = []
	for k in _units_data.keys():
		var uid := int(k)
		var u: RtsUnitData = _units_data[uid]
		if not u.alive:
			continue
		if faction_filter != "" and u.faction != faction_filter:
			continue
		out.append(uid)
	return out

func sync_unit_transform(unit_id: int) -> void:
	if not _units_data.has(unit_id):
		return
	var u: RtsUnitData = _units_data[unit_id]
	if _units_node.has(unit_id):
		var raw_n: Variant = _units_node[unit_id]
		if raw_n is Node3D and is_instance_valid(raw_n):
			var n := raw_n as Node3D
			u.position = n.position
			u.yaw = n.rotation.y
		else:
			_units_node.erase(unit_id)
	if u.alive:
		grid.update_circle(unit_id, u.position.x, u.position.z, u.radius)
	else:
		grid.remove(unit_id)

func sync_all_transforms() -> void:
	for k in _units_data.keys():
		sync_unit_transform(int(k))

func query_radius(center: Vector3, radius: float, faction_filter: String = "") -> Array[int]:
	grid.query_radius(center.x, center.z, radius, _tmp_ids)
	var out: Array[int] = []
	for uid in _tmp_ids:
		if not _units_data.has(uid):
			continue
		var u: RtsUnitData = _units_data[uid]
		if not u.alive:
			continue
		if faction_filter != "" and u.faction != faction_filter:
			continue
		var dx := u.position.x - center.x
		var dz := u.position.z - center.z
		var eff_r := radius + u.radius
		if dx * dx + dz * dz <= eff_r * eff_r:
			out.append(uid)
	return out

func query_world_point(world_pos: Vector3, pick_margin: float = 0.85, faction_filter: String = "") -> int:
	var candidates := query_radius(world_pos, 4.5 + pick_margin, faction_filter)
	var best_id := -1
	var best_d2 := INF
	for uid in candidates:
		var u: RtsUnitData = _units_data[uid]
		if not u.selectable:
			continue
		var dx := u.position.x - world_pos.x
		var dz := u.position.z - world_pos.z
		var d2 := dx * dx + dz * dz
		var max_r := u.radius + pick_margin
		if d2 <= max_r * max_r and d2 < best_d2:
			best_d2 = d2
			best_id = uid
	return best_id

func serialize_all(territory_filter: String = "") -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for k in _units_data.keys():
		var uid := int(k)
		sync_unit_transform(uid)
		var u: RtsUnitData = _units_data[uid]
		if territory_filter != "" and u.territory_id != territory_filter:
			continue
		out.append(u.to_dict())
	return out

func load_serialized_snapshots(entries: Array) -> void:
	for raw in entries:
		if raw is Dictionary:
			var u := DataCls.from_dict(raw as Dictionary)
			if u.unit_id > 0:
				register_unit(u, null)

func get_stats() -> Dictionary:
	return {
		"registered": _units_data.size(),
		"grid": grid.get_stats(),
	}
