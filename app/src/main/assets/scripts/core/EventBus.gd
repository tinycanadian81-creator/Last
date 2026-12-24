extends Node

# Global decoupled signal hub (autoloaded as EventBus; no class_name to avoid shadowing).
signal ammo_changed(current: int, base_max: int, reserve_cap: int)
signal ammo_depleted()
signal zombie_killed(kind: String, pos: Vector3, by_ram: bool)
signal wreck_destroyed(pos: Vector3, burning: bool)
signal crate_destroyed(kind: String, pos: Vector3)
signal building_collapsed(building_id: int, center: Vector3)
signal weather_changed(mode: String)
signal settings_changed(key: String, value: Variant)
signal mission_stage_changed(stage_id: String)
signal player_damaged(hp: float, max_hp: float)

# RTS foundation signals (Phase 1)
signal rts_unit_registered(unit_id: int, unit_type: String, faction: String)
signal rts_unit_unregistered(unit_id: int)
signal rts_selection_changed(unit_ids: Array)
signal rts_command_issued(command_type: String, unit_ids: Array, target_pos: Vector3, target_unit_id: int)
signal rts_camera_moved(focus_pos: Vector3, zoom_dist: float, yaw_rad: float)
signal rts_fold_layout_changed(is_expanded: bool, viewport_size: Vector2)
