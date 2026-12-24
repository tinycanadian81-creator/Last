extends Node
class_name CommandSystem

# Phase 1 RTS command dispatch & per-unit queue foundation.
# Emits structured commands via EventBus so movement/combat/transport phases plug in cleanly.

signal command_dispatched(cmd_type: String, unit_ids: Array[int], target_pos: Vector3, target_unit_id: int)

const TypesCls := preload("res://scripts/rts/core/RtsTypes.gd")

var registry: RtsUnitRegistry = null

func bind_registry(p_registry: RtsUnitRegistry) -> void:
	registry = p_registry

func issue_command(
	cmd_type: String,
	unit_ids: Array[int],
	target_pos: Vector3 = Vector3.ZERO,
	target_unit_id: int = -1,
	append_to_queue: bool = false
) -> bool:
	if registry == null or unit_ids.is_empty():
		return false
	if not TypesCls.is_valid_command(cmd_type):
		push_warning("CommandSystem: rejected unknown command '%s'" % cmd_type)
		return false

	var valid_ids: Array[int] = []
	for uid in unit_ids:
		var u := registry.get_unit_data(uid)
		if u == null or not u.alive:
			continue
		var entry := {
			"type": cmd_type,
			"target_pos": Vector3(target_pos.x, 0.0, target_pos.z),
			"target_unit_id": target_unit_id,
		}
		if not append_to_queue:
			u.command_queue.clear()
		u.command_queue.append(entry)
		u.state = _state_for_command(cmd_type)
		valid_ids.append(uid)

	if valid_ids.is_empty():
		return false

	var copy: Array[int] = []
	copy.assign(valid_ids)
	command_dispatched.emit(cmd_type, copy, target_pos, target_unit_id)
	var bus := get_node_or_null("/root/EventBus")
	if bus != null and bus.has_signal("rts_command_issued"):
		bus.emit_signal("rts_command_issued", cmd_type, copy, target_pos, target_unit_id)
	return true

func issue_contextual(unit_ids: Array[int], world_pos: Vector3, hit_unit_id: int = -1, append_to_queue: bool = false) -> String:
	if registry == null or unit_ids.is_empty():
		return TypesCls.CMD_NONE
	var chosen := TypesCls.CMD_MOVE
	if hit_unit_id > 0:
		var tgt := registry.get_unit_data(hit_unit_id)
		if tgt != null and tgt.alive:
			if tgt.faction == TypesCls.FACTION_ZOMBIE:
				chosen = TypesCls.CMD_ATTACK_TARGET
			elif tgt.faction == TypesCls.FACTION_CIVILIAN:
				chosen = TypesCls.CMD_INTERACT
			elif tgt.faction == TypesCls.FACTION_PLAYER or tgt.faction == TypesCls.FACTION_ALLY:
				chosen = TypesCls.CMD_FOLLOW
	issue_command(chosen, unit_ids, world_pos, hit_unit_id, append_to_queue)
	return chosen

func pop_next_command(unit_id: int) -> Dictionary:
	if registry == null:
		return {}
	var u := registry.get_unit_data(unit_id)
	if u == null or u.command_queue.is_empty():
		return {}
	return u.command_queue.pop_front() as Dictionary

static func _state_for_command(cmd_type: String) -> String:
	match cmd_type:
		TypesCls.CMD_MOVE:
			return "moving"
		TypesCls.CMD_ATTACK_MOVE:
			return "attack_moving"
		TypesCls.CMD_ATTACK_TARGET:
			return "attacking"
		TypesCls.CMD_HOLD:
			return "holding"
		TypesCls.CMD_FOLLOW:
			return "following"
		TypesCls.CMD_INTERACT:
			return "interacting"
		_:
			return "idle"
