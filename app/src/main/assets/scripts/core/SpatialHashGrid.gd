extends RefCounted
class_name SpatialHashGrid

# Fast 2D (XZ plane) spatial hash grid for broadphase collision, AI, and projectile queries.
var cell_size: float = 8.0
var _inv_cell: float = 0.125
var _cells: Dictionary = {}       # int key -> Array[int] (entity ids)
var _entity_cells: Dictionary = {} # int id -> Array[int] (cell keys currently occupied)

func _init(p_cell_size: float = 8.0) -> void:
	cell_size = maxf(1.0, p_cell_size)
	_inv_cell = 1.0 / cell_size

func clear() -> void:
	_cells.clear()
	_entity_cells.clear()

static func _key(cx: int, cz: int) -> int:
	# Pack signed 2D grid coordinates into one 64-bit integer without String allocation.
	return ((cx + 32768) << 16) | ((cz + 32768) & 0xFFFF)

func _to_cell(v: float) -> int:
	return int(floor(v * _inv_cell))

func insert_aabb(id: int, cx: float, cz: float, hw: float, hd: float) -> void:
	remove(id)
	var min_x := _to_cell(cx - hw)
	var max_x := _to_cell(cx + hw)
	var min_z := _to_cell(cz - hd)
	var max_z := _to_cell(cz + hd)
	var occupied: Array[int] = []
	for gx in range(min_x, max_x + 1):
		for gz in range(min_z, max_z + 1):
			var k := _key(gx, gz)
			occupied.append(k)
			if not _cells.has(k):
				var bucket: Array[int] = [id]
				_cells[k] = bucket
			else:
				(_cells[k] as Array[int]).append(id)
	_entity_cells[id] = occupied

func insert_point(id: int, x: float, z: float) -> void:
	var k := _key(_to_cell(x), _to_cell(z))
	if _entity_cells.has(id):
		var prev: Array[int] = _entity_cells[id]
		if prev.size() == 1 and prev[0] == k:
			return
		remove(id)
	var occupied: Array[int] = [k]
	if not _cells.has(k):
		var bucket: Array[int] = [id]
		_cells[k] = bucket
	else:
		(_cells[k] as Array[int]).append(id)
	_entity_cells[id] = occupied

func insert_circle(id: int, x: float, z: float, r: float) -> void:
	insert_aabb(id, x, z, r, r)

func update_circle(id: int, x: float, z: float, r: float) -> void:
	var min_x := _to_cell(x - r)
	var max_x := _to_cell(x + r)
	var min_z := _to_cell(z - r)
	var max_z := _to_cell(z + r)
	if _entity_cells.has(id):
		var prev: Array[int] = _entity_cells[id]
		var expected_count := (max_x - min_x + 1) * (max_z - min_z + 1)
		if prev.size() == expected_count and expected_count == 1:
			if prev[0] == _key(min_x, min_z):
				return
	insert_aabb(id, x, z, r, r)

func remove(id: int) -> void:
	if not _entity_cells.has(id):
		return
	var occupied: Array[int] = _entity_cells[id]
	for k in occupied:
		if _cells.has(k):
			var bucket: Array[int] = _cells[k]
			var idx := bucket.find(id)
			if idx >= 0:
				var last_i := bucket.size() - 1
				bucket[idx] = bucket[last_i]
				bucket.resize(last_i)
			if bucket.is_empty():
				_cells.erase(k)
	_entity_cells.erase(id)

func query_aabb(cx: float, cz: float, hw: float, hd: float, out_ids: Array[int]) -> void:
	out_ids.clear()
	var min_x := _to_cell(cx - hw)
	var max_x := _to_cell(cx + hw)
	var min_z := _to_cell(cz - hd)
	var max_z := _to_cell(cz + hd)
	var is_single_cell := (min_x == max_x and min_z == max_z)
	if is_single_cell:
		var k := _key(min_x, min_z)
		if _cells.has(k):
			out_ids.append_array(_cells[k] as Array[int])
		return
	var seen := {}
	for gx in range(min_x, max_x + 1):
		for gz in range(min_z, max_z + 1):
			var k := _key(gx, gz)
			if not _cells.has(k):
				continue
			for eid in (_cells[k] as Array[int]):
				if not seen.has(eid):
					seen[eid] = true
					out_ids.append(eid)

func query_radius(x: float, z: float, radius: float, out_ids: Array[int]) -> void:
	query_aabb(x, z, radius, radius, out_ids)

func query_segment(p0: Vector3, p1: Vector3, margin: float, out_ids: Array[int]) -> void:
	var min_x := minf(p0.x, p1.x) - margin
	var max_x := maxf(p0.x, p1.x) + margin
	var min_z := minf(p0.z, p1.z) - margin
	var max_z := maxf(p0.z, p1.z) + margin
	query_aabb((min_x + max_x) * 0.5, (min_z + max_z) * 0.5, (max_x - min_x) * 0.5, (max_z - min_z) * 0.5, out_ids)

func get_stats() -> Dictionary:
	return {"cells": _cells.size(), "entities": _entity_cells.size(), "cell_size": cell_size}
