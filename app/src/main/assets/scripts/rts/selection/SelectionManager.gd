extends Node
class_name SelectionManager

# Phase 1 RTS selection foundation: single tap, box multi-select, additive toggle,
# and EventBus broadcast backed by RtsUnitRegistry + SpatialHashGrid.

signal selection_updated(unit_ids: Array[int])

const TypesCls := preload("res://scripts/rts/core/RtsTypes.gd")

var registry: RtsUnitRegistry = null
var selected_ids: Array[int] = []
var allowed_faction: String = TypesCls.FACTION_PLAYER

func bind_registry(p_registry: RtsUnitRegistry) -> void:
	registry = p_registry

func clear_selection() -> void:
	if selected_ids.is_empty():
		return
	selected_ids.clear()
	_emit_selection()

func get_selected_ids() -> Array[int]:
	return _copy_ids(selected_ids)

func has_selection() -> bool:
	return not selected_ids.is_empty()

func select_single(unit_id: int, additive: bool = false) -> void:
	if registry == null:
		return
	var u := registry.get_unit_data(unit_id)
	if u == null or not u.alive or not u.selectable:
		if not additive:
			clear_selection()
		return
	if allowed_faction != "" and u.faction != allowed_faction:
		return

	if additive:
		var idx := selected_ids.find(unit_id)
		if idx >= 0:
			selected_ids.remove_at(idx)
		else:
			selected_ids.append(unit_id)
	else:
		selected_ids = [unit_id]
	_emit_selection()

func select_at_world_point(world_pos: Vector3, additive: bool = false, pick_margin: float = 0.85) -> int:
	if registry == null:
		return -1
	var uid := registry.query_world_point(world_pos, pick_margin, allowed_faction)
	if uid > 0:
		select_single(uid, additive)
	elif not additive:
		clear_selection()
	return uid

func select_in_screen_rect(cam: Camera3D, rect: Rect2, additive: bool = false) -> Array[int]:
	if registry == null or cam == null:
		return _copy_ids(selected_ids)
	var norm_rect := rect.abs()
	var next_ids: Array[int] = []
	if additive:
		next_ids.assign(selected_ids)
	for uid in registry.get_all_ids(allowed_faction):
		var u := registry.get_unit_data(uid)
		if u == null or not u.selectable:
			continue
		if cam.is_position_behind(u.position):
			continue
		var sp := cam.unproject_position(u.position)
		if norm_rect.has_point(sp):
			if not next_ids.has(uid):
				next_ids.append(uid)
	selected_ids = next_ids
	_emit_selection()
	return _copy_ids(selected_ids)

func remove_unit(unit_id: int) -> void:
	var idx := selected_ids.find(unit_id)
	if idx >= 0:
		selected_ids.remove_at(idx)
		_emit_selection()

func _emit_selection() -> void:
	var copy := _copy_ids(selected_ids)
	selection_updated.emit(copy)
	var bus := get_node_or_null("/root/EventBus")
	if bus != null and bus.has_signal("rts_selection_changed"):
		bus.emit_signal("rts_selection_changed", copy)

static func _copy_ids(src: Array[int]) -> Array[int]:
	var out: Array[int] = []
	out.assign(src)
	return out
