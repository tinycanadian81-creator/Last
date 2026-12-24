extends RefCounted
class_name RtsUnitData

# Serializable RTS unit snapshot prepared for SaveManager v2 and territory state persistence.

const TypesCls := preload("res://scripts/rts/core/RtsTypes.gd")

var schema_version: int = TypesCls.SAVE_SCHEMA_RTS_VERSION
var unit_id: int = -1
var archetype_id: String = ""
var display_name: String = ""
var unit_class: String = TypesCls.UNIT_CLASS_INFANTRY
var faction: String = TypesCls.FACTION_PLAYER
var territory_id: String = "chebarkul_garrison"
var group_id: int = -1

var position: Vector3 = Vector3.ZERO
var yaw: float = 0.0
var radius: float = 1.2
var hp: float = 100.0
var max_hp: float = 100.0
var ammo: int = 0
var max_ammo: int = 0
var fuel: float = 0.0
var max_fuel: float = 0.0
var alive: bool = true
var selectable: bool = true
var state: String = "idle"
var passenger_count: int = 0
var passenger_capacity: int = 0
var command_queue: Array[Dictionary] = []

static func create_unit(
	p_id: int,
	p_archetype: String,
	p_name: String,
	p_class: String,
	p_faction: String,
	p_pos: Vector3,
	p_radius: float = 1.2,
	p_max_hp: float = 100.0
) -> RtsUnitData:
	var u := RtsUnitData.new()
	u.unit_id = p_id
	u.archetype_id = p_archetype
	u.display_name = p_name
	u.unit_class = p_class
	u.faction = p_faction
	u.position = Vector3(p_pos.x, p_pos.y, p_pos.z)
	u.radius = maxf(0.25, p_radius)
	u.max_hp = maxf(1.0, p_max_hp)
	u.hp = u.max_hp
	return u

func to_dict() -> Dictionary:
	var serialized_cmds: Array[Dictionary] = []
	for cmd in command_queue:
		var raw_tp: Variant = cmd.get("target_pos", Vector3.ZERO)
		var tp := raw_tp as Vector3 if raw_tp is Vector3 else Vector3.ZERO
		serialized_cmds.append({
			"type": String(cmd.get("type", TypesCls.CMD_NONE)),
			"target_pos": [tp.x, tp.y, tp.z],
			"target_unit_id": int(cmd.get("target_unit_id", -1)),
		})
	return {
		"schema_version": schema_version,
		"unit_id": unit_id,
		"archetype_id": archetype_id,
		"display_name": display_name,
		"unit_class": unit_class,
		"faction": faction,
		"territory_id": territory_id,
		"group_id": group_id,
		"position": [position.x, position.y, position.z],
		"yaw": yaw,
		"radius": radius,
		"hp": hp,
		"max_hp": max_hp,
		"ammo": ammo,
		"max_ammo": max_ammo,
		"fuel": fuel,
		"max_fuel": max_fuel,
		"alive": alive,
		"selectable": selectable,
		"state": state,
		"passenger_count": passenger_count,
		"passenger_capacity": passenger_capacity,
		"command_queue": serialized_cmds,
	}

static func from_dict(src: Dictionary) -> RtsUnitData:
	var u := RtsUnitData.new()
	u.schema_version = int(src.get("schema_version", TypesCls.SAVE_SCHEMA_RTS_VERSION))
	u.unit_id = int(src.get("unit_id", -1))
	u.archetype_id = String(src.get("archetype_id", ""))
	u.display_name = String(src.get("display_name", ""))
	u.unit_class = String(src.get("unit_class", TypesCls.UNIT_CLASS_INFANTRY))
	u.faction = String(src.get("faction", TypesCls.FACTION_PLAYER))
	u.territory_id = String(src.get("territory_id", "chebarkul_garrison"))
	u.group_id = int(src.get("group_id", -1))

	var pos_arr: Variant = src.get("position", [0.0, 0.0, 0.0])
	if pos_arr is Array and (pos_arr as Array).size() >= 3:
		var pa := pos_arr as Array
		u.position = Vector3(float(pa[0]), float(pa[1]), float(pa[2]))

	u.yaw = float(src.get("yaw", 0.0))
	u.radius = maxf(0.25, float(src.get("radius", 1.2)))
	u.max_hp = maxf(1.0, float(src.get("max_hp", 100.0)))
	u.hp = clampf(float(src.get("hp", u.max_hp)), 0.0, u.max_hp)
	u.ammo = maxi(0, int(src.get("ammo", 0)))
	u.max_ammo = maxi(0, int(src.get("max_ammo", 0)))
	u.fuel = maxf(0.0, float(src.get("fuel", 0.0)))
	u.max_fuel = maxf(0.0, float(src.get("max_fuel", 0.0)))
	u.alive = bool(src.get("alive", true)) and u.hp > 0.0
	u.selectable = bool(src.get("selectable", true))
	u.state = String(src.get("state", "idle"))
	u.passenger_count = maxi(0, int(src.get("passenger_count", 0)))
	u.passenger_capacity = maxi(0, int(src.get("passenger_capacity", 0)))
	if u.passenger_capacity > 0:
		u.passenger_count = mini(u.passenger_count, u.passenger_capacity)

	u.command_queue.clear()
	var raw_cmds: Variant = src.get("command_queue", [])
	if raw_cmds is Array:
		for item in (raw_cmds as Array):
			if item is Dictionary:
				var d := item as Dictionary
				var ctype := String(d.get("type", TypesCls.CMD_NONE))
				if not TypesCls.is_valid_command(ctype):
					continue
				var t_arr: Variant = d.get("target_pos", [0.0, 0.0, 0.0])
				var t_pos := Vector3.ZERO
				if t_arr is Array and (t_arr as Array).size() >= 3:
					var ta := t_arr as Array
					t_pos = Vector3(float(ta[0]), float(ta[1]), float(ta[2]))
				u.command_queue.append({
					"type": ctype,
					"target_pos": t_pos,
					"target_unit_id": int(d.get("target_unit_id", -1)),
				})
	return u
