extends RefCounted
class_name RtsResponsiveLayout

# Computes adaptive RTS layout metrics for both Samsung Galaxy Z Fold4 displays
# (folded cover screen vs unfolded inner display) without duplicating UI trees.

const EXPANDED_ASPECT_THRESHOLD := 1.40
const EXPANDED_MIN_WIDTH_PX := 860.0
const MIN_TOUCH_PX := 56.0 # ~48dp safe touch target floor at 1280x720 stretch baseline

static func compute(viewport: Viewport) -> Dictionary:
	var vp_size := Vector2(1280.0, 720.0)
	if viewport != null:
		var r := viewport.get_visible_rect()
		if r.size.x > 0.0 and r.size.y > 0.0:
			vp_size = r.size

	var aspect := vp_size.x / maxf(1.0, vp_size.y)
	# Unfolded Fold4 inner screen is near-square (aspect ~1.20) with large width;
	# folded cover screen in landscape is wide/compact, in portrait is narrow.
	var is_unfolded_like := (vp_size.x >= EXPANDED_MIN_WIDTH_PX and aspect >= 1.05 and aspect <= EXPANDED_ASPECT_THRESHOLD)
	var is_wide := vp_size.x >= 1100.0
	var is_expanded := is_unfolded_like or is_wide

	var safe_top := 10.0
	var safe_bottom := 10.0
	var safe_left := 10.0
	var safe_right := 10.0

	if OS.has_feature("mobile"):
		var win_sz := Vector2(DisplayServer.window_get_size())
		if win_sz.x > 0.0 and win_sz.y > 0.0:
			var safe_rect := Rect2(DisplayServer.get_display_safe_area())
			var sx := vp_size.x / win_sz.x
			var sy := vp_size.y / win_sz.y
			safe_left = maxf(safe_left, safe_rect.position.x * sx)
			safe_top = maxf(safe_top, safe_rect.position.y * sy)
			safe_right = maxf(safe_right, maxf(0.0, win_sz.x - safe_rect.end.x) * sx)
			safe_bottom = maxf(safe_bottom, maxf(0.0, win_sz.y - safe_rect.end.y) * sy)

	return {
		"viewport_size": vp_size,
		"aspect": aspect,
		"is_expanded": is_expanded,
		"is_unfolded_like": is_unfolded_like,
		"safe_margins": {
			"left": safe_left,
			"top": safe_top,
			"right": safe_right,
			"bottom": safe_bottom,
		},
		"top_bar_height": 54.0 if is_expanded else 48.0,
		"minimap_size": Vector2(184.0, 148.0) if is_expanded else Vector2(138.0, 110.0),
		"command_panel_width": 320.0 if is_expanded else 236.0,
		"command_panel_height": 124.0 if is_expanded else 108.0,
		"min_touch_px": MIN_TOUCH_PX,
	}
