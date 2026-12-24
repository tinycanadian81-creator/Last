extends Node
class_name RtsCoreBootstrap

# Phase 1 RTS foundation coordinator.
# Connects RtsUnitRegistry, SelectionManager, CommandSystem, and optional RtsCameraController
# without altering existing mission loops until Phase 2+ switchover.

const RegistryCls := preload("res://scripts/rts/units/RtsUnitRegistry.gd")
const SelectionCls := preload("res://scripts/rts/selection/SelectionManager.gd")
const CommandCls := preload("res://scripts/rts/commands/CommandSystem.gd")
const CameraCls := preload("res://scripts/rts/camera/RtsCameraController.gd")

var registry: RtsUnitRegistry = null
var selection: SelectionManager = null
var commands: CommandSystem = null
var rts_camera: RtsCameraController = null

func _ready() -> void:
	ensure_initialized()

func ensure_initialized() -> void:
	if registry == null:
		registry = RegistryCls.new()
		registry.name = "RtsUnitRegistry"
		add_child(registry)
	if selection == null:
		selection = SelectionCls.new()
		selection.name = "SelectionManager"
		selection.bind_registry(registry)
		add_child(selection)
	if commands == null:
		commands = CommandCls.new()
		commands.name = "CommandSystem"
		commands.bind_registry(registry)
		add_child(commands)

	var bus := get_node_or_null("/root/EventBus")
	if bus != null and bus.has_signal("rts_unit_unregistered"):
		if not bus.is_connected("rts_unit_unregistered", _on_unit_unregistered):
			bus.connect("rts_unit_unregistered", _on_unit_unregistered)

func _exit_tree() -> void:
	var bus := get_node_or_null("/root/EventBus")
	if bus != null and bus.has_signal("rts_unit_unregistered"):
		if bus.is_connected("rts_unit_unregistered", _on_unit_unregistered):
			bus.disconnect("rts_unit_unregistered", _on_unit_unregistered)

func attach_camera(cam: RtsCameraController) -> void:
	rts_camera = cam

func create_camera(parent: Node = null, make_current: bool = false) -> RtsCameraController:
	if rts_camera != null and is_instance_valid(rts_camera):
		rts_camera.current = make_current
		return rts_camera
	var cam := CameraCls.new()
	cam.name = "RtsCameraController"
	cam.current = make_current
	if parent != null:
		parent.add_child(cam)
	else:
		add_child(cam)
	rts_camera = cam
	return cam

func _on_unit_unregistered(unit_id: int) -> void:
	if selection != null:
		selection.remove_unit(unit_id)

func serialize_state(territory_filter: String = "") -> Dictionary:
	ensure_initialized()
	var out := {
		"units": registry.serialize_all(territory_filter),
		"selected_ids": selection.get_selected_ids(),
	}
	if rts_camera != null and is_instance_valid(rts_camera):
		out["camera"] = rts_camera.get_state_snapshot()
	return out

func get_stats() -> Dictionary:
	ensure_initialized()
	return {
		"registry": registry.get_stats(),
		"selected_count": selection.selected_ids.size(),
		"has_rts_camera": rts_camera != null and is_instance_valid(rts_camera),
	}
