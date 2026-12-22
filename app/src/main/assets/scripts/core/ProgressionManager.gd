extends Node

# Autoloaded economy, garage, vehicle upgrade & base progression manager.
# No class_name to avoid shadowing the ProgressionManager autoload singleton.

signal progression_changed()

var _dirty: bool = false
var _save_timer: float = 0.0

func _ready() -> void:
	var bus := get_node_or_null("/root/EventBus")
	if bus != null:
		if bus.has_signal("zombie_killed") and not bus.is_connected("zombie_killed", _on_zombie_killed):
			bus.connect("zombie_killed", _on_zombie_killed)
		if bus.has_signal("wreck_destroyed") and not bus.is_connected("wreck_destroyed", _on_wreck_destroyed):
			bus.connect("wreck_destroyed", _on_wreck_destroyed)
		if bus.has_signal("crate_destroyed") and not bus.is_connected("crate_destroyed", _on_crate_destroyed):
			bus.connect("crate_destroyed", _on_crate_destroyed)
		if bus.has_signal("building_collapsed") and not bus.is_connected("building_collapsed", _on_building_collapsed):
			bus.connect("building_collapsed", _on_building_collapsed)

func _process(dt: float) -> void:
	if _dirty:
		_save_timer += dt
		if _save_timer >= 6.0:
			flush_save()

func _prog() -> Dictionary:
	var sm := get_node_or_null("/root/SaveManager")
	if sm == null:
		return {}
	if not sm.data.has("progression") or not (sm.data["progression"] is Dictionary):
		sm.data["progression"] = {}
	return sm.data["progression"] as Dictionary

func flush_save() -> void:
	_dirty = false
	_save_timer = 0.0
	var sm := get_node_or_null("/root/SaveManager")
	if sm != null:
		sm.save_data()

func _mark_dirty() -> void:
	_dirty = true
	progression_changed.emit()

func get_credits() -> int:
	return int(_prog().get("credits", 0))

func get_scrap() -> int:
	return int(_prog().get("scrap", 0))

func get_xp() -> int:
	return int(_prog().get("xp", 0))

func get_total_kills() -> int:
	return int(_prog().get("total_kills", 0))

func get_total_rams() -> int:
	return int(_prog().get("total_rams", 0))

func get_selected_vehicle() -> String:
	var v := String(_prog().get("selected_vehicle", "btr80a"))
	return v if is_vehicle_unlocked(v) else "btr80a"

func select_vehicle(v_id: String) -> bool:
	if not is_vehicle_unlocked(v_id):
		return false
	_prog()["selected_vehicle"] = v_id
	flush_save()
	progression_changed.emit()
	return true

func is_vehicle_unlocked(v_id: String) -> bool:
	if not UpgradeData.VEHICLES.has(v_id):
		return false
	if bool(UpgradeData.VEHICLES[v_id].get("default_unlocked", false)):
		return true
	var ul: Array = _prog().get("unlocked_vehicles", ["btr80a", "abrams"])
	return ul.has(v_id)

func buy_vehicle(v_id: String) -> bool:
	if is_vehicle_unlocked(v_id) or not UpgradeData.VEHICLES.has(v_id):
		return false
	var cfg: Dictionary = UpgradeData.VEHICLES[v_id]
	var cost_c := int(cfg["cost_credits"])
	var cost_s := int(cfg["cost_scrap"])
	if get_credits() < cost_c or get_scrap() < cost_s:
		return false
	var p := _prog()
	p["credits"] = get_credits() - cost_c
	p["scrap"] = get_scrap() - cost_s
	var ul: Array = p.get("unlocked_vehicles", ["btr80a", "abrams"])
	if not ul.has(v_id):
		ul.append(v_id)
	p["unlocked_vehicles"] = ul
	p["selected_vehicle"] = v_id
	flush_save()
	progression_changed.emit()
	return true

func get_vehicle_upgrade_levels(v_id: String) -> Dictionary:
	var all_u: Dictionary = _prog().get("vehicle_upgrades", {})
	if all_u.has(v_id) and all_u[v_id] is Dictionary:
		return all_u[v_id] as Dictionary
	return {}

func get_vehicle_upgrade_level(v_id: String, track_id: String) -> int:
	return int(get_vehicle_upgrade_levels(v_id).get(track_id, 0))

func buy_vehicle_upgrade(v_id: String, track_id: String) -> bool:
	if not is_vehicle_unlocked(v_id) or not UpgradeData.VEHICLE_UPGRADES.has(track_id):
		return false
	var cur := get_vehicle_upgrade_level(v_id, track_id)
	var cost := UpgradeData.get_vehicle_upgrade_cost(track_id, cur)
	if bool(cost["maxed"]):
		return false
	var cost_c := int(cost["credits"])
	var cost_s := int(cost["scrap"])
	if get_credits() < cost_c or get_scrap() < cost_s:
		return false
	var p := _prog()
	p["credits"] = get_credits() - cost_c
	p["scrap"] = get_scrap() - cost_s
	if not p.has("vehicle_upgrades") or not (p["vehicle_upgrades"] is Dictionary):
		p["vehicle_upgrades"] = {}
	var vu: Dictionary = p["vehicle_upgrades"]
	if not vu.has(v_id) or not (vu[v_id] is Dictionary):
		vu[v_id] = {}
	(vu[v_id] as Dictionary)[track_id] = cur + 1
	flush_save()
	progression_changed.emit()
	return true

func get_base_level(base_id: String) -> int:
	var bu: Dictionary = _prog().get("base_upgrades", {})
	return int(bu.get(base_id, 0))

func buy_base_upgrade(base_id: String) -> bool:
	if not UpgradeData.BASE_UPGRADES.has(base_id):
		return false
	var cur := get_base_level(base_id)
	var cost := UpgradeData.get_base_upgrade_cost(base_id, cur)
	if bool(cost["maxed"]):
		return false
	var cost_c := int(cost["credits"])
	var cost_s := int(cost["scrap"])
	if get_credits() < cost_c or get_scrap() < cost_s:
		return false
	var p := _prog()
	p["credits"] = get_credits() - cost_c
	p["scrap"] = get_scrap() - cost_s
	if not p.has("base_upgrades") or not (p["base_upgrades"] is Dictionary):
		p["base_upgrades"] = {}
	(p["base_upgrades"] as Dictionary)[base_id] = cur + 1
	flush_save()
	progression_changed.emit()
	return true

func get_modified_vehicle_spec(v_id: String) -> Dictionary:
	var base_spec := VehicleData.get_spec(v_id)
	return UpgradeData.apply_upgrades_to_spec(base_spec, get_vehicle_upgrade_levels(v_id), get_base_level("armory"))

func get_credits_multiplier() -> float:
	return 1.0 + float(get_base_level("comms_hq")) * 0.12

func get_scrap_multiplier() -> float:
	return 1.0 + float(get_base_level("barracks")) * 0.15

func get_ammo_pickup_multiplier() -> float:
	return 1.0 + float(get_base_level("armory")) * 0.20

func get_repair_cooldown_multiplier() -> float:
	return maxf(0.45, 1.0 - float(get_base_level("repair_bay")) * 0.15)

func get_squad_hp_multiplier() -> float:
	return 1.0 + float(get_base_level("barracks")) * 0.10

func award_currency(credits_add: int, scrap_add: int, xp_add: int, flush_now: bool = false) -> void:
	var p := _prog()
	var c_val := int(round(float(credits_add) * get_credits_multiplier()))
	var s_val := int(round(float(scrap_add) * get_scrap_multiplier()))
	p["credits"] = get_credits() + maxi(0, c_val)
	p["scrap"] = get_scrap() + maxi(0, s_val)
	p["xp"] = get_xp() + maxi(0, xp_add)
	if flush_now:
		flush_save()
		progression_changed.emit()
	else:
		_mark_dirty()

func award_mission_bonus(credits_add: int, scrap_add: int, xp_add: int) -> void:
	award_currency(credits_add, scrap_add, xp_add, true)

func _on_zombie_killed(kind: String, _pos: Vector3, by_ram: bool) -> void:
	var c := 8
	var s := 1
	var x := 10
	match kind:
		"fast":
			c = 12; s = 1; x = 14
		"brute":
			c = 28; s = 4; x = 32
		"exploder":
			c = 18; s = 2; x = 22
		"boss":
			c = 220; s = 35; x = 250
	if by_ram:
		c += 5
		_prog()["total_rams"] = get_total_rams() + 1
	_prog()["total_kills"] = get_total_kills() + 1
	award_currency(c, s, x, kind == "boss")

func _on_wreck_destroyed(_pos: Vector3, _burning: bool) -> void:
	award_currency(18, 5, 16, false)

func _on_crate_destroyed(_kind: String, _pos: Vector3) -> void:
	award_currency(8, 2, 6, false)

func _on_building_collapsed(_building_id: int, _center: Vector3) -> void:
	award_currency(45, 14, 40, false)

func get_mission_rank(mission_id: String) -> String:
	var ranks: Dictionary = _prog().get("mission_ranks", {})
	return String(ranks.get(mission_id, ""))

func is_mission_unlocked(mission_id: String) -> bool:
	var idx := MissionData.get_index(mission_id)
	if idx <= 0:
		return true
	var prev_id := MissionData.MISSION_ORDER[idx - 1]
	return not get_mission_rank(prev_id).is_empty()

func record_mission_result(mission_id: String, rank: String, credits_add: int, scrap_add: int, xp_add: int) -> void:
	var p := _prog()
	if not p.has("mission_ranks") or not (p["mission_ranks"] is Dictionary):
		p["mission_ranks"] = {}
	var ranks: Dictionary = p["mission_ranks"]
	var old_rank := String(ranks.get(mission_id, ""))
	if MissionData.rank_value(rank) > MissionData.rank_value(old_rank):
		ranks[mission_id] = rank
	award_mission_bonus(credits_add, scrap_add, xp_add)
