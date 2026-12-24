extends Control
class_name RtsHudShell

# Phase 1 single adaptive RTS HUD container for Galaxy Z Fold4 (folded & unfolded displays).
# Provides anchored slots only; full economy/build/minimap widgets land in later phases.

const LayoutCls := preload("res://scripts/ui/rts/RtsResponsiveLayout.gd")

var top_bar_slot: PanelContainer = null
var minimap_slot: PanelContainer = null
var selection_slot: PanelContainer = null
var command_slot: PanelContainer = null
var _selection_lbl: Label = null
var _layout_mode_lbl: Label = null
var _last_expanded: bool = false
var _last_vp_size: Vector2 = Vector2.ZERO

func _ready() -> void:
	theme = UiThemeHelper.get_theme()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)

	top_bar_slot = _make_slot("TopBarSlot")
	minimap_slot = _make_slot("MinimapSlot")
	selection_slot = _make_slot("SelectionSlot")
	command_slot = _make_slot("CommandSlot")

	_layout_mode_lbl = Label.new()
	_layout_mode_lbl.text = "RTS"
	top_bar_slot.add_child(_layout_mode_lbl)

	_selection_lbl = Label.new()
	_selection_lbl.text = "Выбрано: 0"
	selection_slot.add_child(_selection_lbl)

	var vp := get_viewport()
	if vp != null and not vp.size_changed.is_connected(apply_responsive_layout):
		vp.size_changed.connect(apply_responsive_layout)

	var bus := get_node_or_null("/root/EventBus")
	if bus != null and bus.has_signal("rts_selection_changed"):
		if not bus.is_connected("rts_selection_changed", _on_selection_changed):
			bus.connect("rts_selection_changed", _on_selection_changed)

	apply_responsive_layout()

func _exit_tree() -> void:
	var vp := get_viewport()
	if vp != null and vp.size_changed.is_connected(apply_responsive_layout):
		vp.size_changed.disconnect(apply_responsive_layout)
	var bus := get_node_or_null("/root/EventBus")
	if bus != null and bus.has_signal("rts_selection_changed"):
		if bus.is_connected("rts_selection_changed", _on_selection_changed):
			bus.disconnect("rts_selection_changed", _on_selection_changed)

func apply_responsive_layout() -> void:
	var cfg := LayoutCls.compute(get_viewport())
	var vp_sz: Vector2 = cfg["viewport_size"]
	var is_exp := bool(cfg["is_expanded"])
	var m: Dictionary = cfg["safe_margins"]
	var top_h := float(cfg["top_bar_height"])
	var mm_sz: Vector2 = cfg["minimap_size"]
	var cmd_w := float(cfg["command_panel_width"])
	var cmd_h := float(cfg["command_panel_height"])

	# Top resource / status bar
	top_bar_slot.position = Vector2(float(m["left"]), float(m["top"]))
	top_bar_slot.size = Vector2(maxf(200.0, vp_sz.x - float(m["left"]) - float(m["right"])), top_h)

	# Bottom-left minimap slot
	minimap_slot.position = Vector2(float(m["left"]), maxf(top_h + 16.0, vp_sz.y - float(m["bottom"]) - mm_sz.y))
	minimap_slot.size = mm_sz

	# Bottom-right command slot
	command_slot.position = Vector2(maxf(float(m["left"]), vp_sz.x - float(m["right"]) - cmd_w), maxf(top_h + 16.0, vp_sz.y - float(m["bottom"]) - cmd_h))
	command_slot.size = Vector2(cmd_w, cmd_h)

	# Bottom-center selection slot (stacks above bottom panels on very narrow viewports)
	var sel_x := minimap_slot.position.x + mm_sz.x + 12.0
	var avail_sel_w := command_slot.position.x - sel_x - 12.0
	if avail_sel_w >= 140.0:
		selection_slot.position = Vector2(sel_x, maxf(top_h + 16.0, vp_sz.y - float(m["bottom"]) - 72.0))
		selection_slot.size = Vector2(avail_sel_w, 72.0)
	else:
		var stack_w := maxf(140.0, vp_sz.x - float(m["left"]) - float(m["right"]))
		var stack_y := maxf(top_h + 12.0, minf(minimap_slot.position.y, command_slot.position.y) - 68.0)
		selection_slot.position = Vector2(float(m["left"]), stack_y)
		selection_slot.size = Vector2(stack_w, 60.0)

	_layout_mode_lbl.text = "RTS // %s" % ("EXPANDED" if is_exp else "COMPACT")

	if is_exp != _last_expanded or vp_sz != _last_vp_size:
		_last_expanded = is_exp
		_last_vp_size = vp_sz
		var bus := get_node_or_null("/root/EventBus")
		if bus != null and bus.has_signal("rts_fold_layout_changed"):
			bus.emit_signal("rts_fold_layout_changed", is_exp, vp_sz)

func _on_selection_changed(unit_ids: Array) -> void:
	if _selection_lbl != null:
		_selection_lbl.text = "Выбрано: %d" % unit_ids.size()

func _make_slot(slot_name: String) -> PanelContainer:
	var p := PanelContainer.new()
	p.name = slot_name
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.10, 0.13, 0.80)
	sb.border_color = Color(0.45, 0.56, 0.42, 0.55)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	p.add_theme_stylebox_override("panel", sb)
	add_child(p)
	return p
