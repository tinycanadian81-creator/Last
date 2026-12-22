extends Control
class_name ObjectiveArrow

# Compact edge-clamped directional beacon pointing toward the active mission objective.

var _target_screen: Vector2 = Vector2.ZERO
var _angle: float = 0.0
var _dist_m: int = 0
var _active: bool = false
var _pulse: float = 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func update_target(cam: Camera3D, player_pos: Vector3, obj_pos: Vector3, show_arrow: bool) -> void:
	if not show_arrow or cam == null:
		_active = false
		queue_redraw()
		return
	var d := Vector2(obj_pos.x - player_pos.x, obj_pos.z - player_pos.z).length()
	_dist_m = int(round(d))
	if d < 14.0:
		_active = false
		queue_redraw()
		return

	var vp := get_viewport_rect().size
	if vp.x < 64.0 or vp.y < 64.0:
		_active = false
		return

	var world_pt := Vector3(obj_pos.x, 1.2, obj_pos.z)
	var sp := cam.unproject_position(world_pt)
	var behind := cam.is_position_behind(world_pt)
	var center := vp * 0.5
	var dir := (sp - center)
	if behind:
		dir = -dir
	if dir.length_squared() < 1.0:
		dir = Vector2.RIGHT

	var margin_x := clampf(vp.x * 0.08, 48.0, 96.0)
	var margin_top := 175.0
	var margin_bot := clampf(vp.y * 0.22, 120.0, 175.0)
	var inside := (not behind) and sp.x > margin_x and sp.x < vp.x - margin_x and sp.y > margin_top and sp.y < vp.y - margin_bot

	if inside:
		_active = false
		queue_redraw()
		return

	_active = true
	dir = dir.normalized()
	_angle = dir.angle()
	var rx := maxf(40.0, (vp.x * 0.5) - margin_x)
	var ry := maxf(40.0, (vp.y * 0.5) - maxf(margin_top, margin_bot) * 0.72)
	var scale_t := minf(rx / maxf(0.001, absf(dir.x)), ry / maxf(0.001, absf(dir.y)))
	_target_screen = center + dir * scale_t
	_target_screen.x = clampf(_target_screen.x, margin_x, vp.x - margin_x)
	_target_screen.y = clampf(_target_screen.y, margin_top, vp.y - margin_bot)
	queue_redraw()

func _process(dt: float) -> void:
	if _active:
		_pulse += dt * 5.0

func _draw() -> void:
	if not _active:
		return
	var p := _target_screen
	var fwd := Vector2(cos(_angle), sin(_angle))
	var right := Vector2(-fwd.y, fwd.x)
	var glow := 0.85 + 0.15 * sin(_pulse)
	var tip := p + fwd * 14.0
	var left_b := p - fwd * 10.0 - right * 10.0
	var right_b := p - fwd * 10.0 + right * 10.0

	draw_circle(p, 16.0, Color(0.05, 0.06, 0.08, 0.62))
	draw_colored_polygon(PackedVector2Array([tip, left_b, right_b]), Color(1.0, 0.76, 0.18, glow))
	draw_polyline(PackedVector2Array([tip, left_b, right_b, tip]), Color(0.18, 0.10, 0.02, 0.9), 1.6)
	var font := ThemeDB.fallback_font
	if font != null:
		draw_string(font, p + Vector2(-18.0, 30.0), "%dм" % _dist_m, HORIZONTAL_ALIGNMENT_CENTER, 36.0, 12, Color(1.0, 0.92, 0.68, 0.95))
